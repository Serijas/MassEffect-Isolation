// Directional sight, in four directions. Included by Chat.dm.
//
// These parts work together:
//   1. VisionDarkness.png softly darkens the view from 100% light in front to
//      about 15% behind the head, and stays bright around the player. It shows a player facing north and turns with them.
//   2. Whether another person can be seen depends on the tile they stand on:
//      in front and beside you fully, diagonally behind 50%, behind not at all.
//   3. VisionThings.png fades out objects and effects behind you in the same way.
//      Effects on a character are seen or hidden together with that character instead, so
//      players always see everything that happens on their own (Serijas), see ShowsOnBody().
//   4. BYOND's own wall shadows are blurred, so they blend with the rest.
//
// CanSee() is the one rule for "can A see B?". Chat, looking and pointing use it.

// Drawing order, from bottom to top. BYOND draws its wall shadows on plane 0,
// so everything that a shadow should cover has to be below that. People and
// doors are two tiles tall. They stand above the shadows, which would otherwise
// cut off the half that reaches over the next tile.
#define GROUND_PLANE -30
#define THINGS_PLANE -20
#define THINGS_MASK_PLANE -5
#define BRIGHT_GRAIN_PLANE -3
#define SHADOW_PLANE 0
#define PEOPLE_PLANE 5
#define EFFECTS_PLANE 6
// For effects on a character. Nothing fades them out, see ShowsOnBody().
#define BODY_EFFECTS_PLANE 7
#define DARKNESS_PLANE 20
#define VIGNETTE_PLANE 40
#define DARK_GRAIN_PLANE 50

// Tenths of a second for people to fade in or out.
#define VISION_FADE_TIME 3

// How solid another person looks, from 0 to 255.
#define SIGHT_FULL 255
#define SIGHT_SENSED 128
#define SIGHT_NONE 0

// People further away than this are off screen, also through the scope of a sniper rifle: its
// view_reach, the tile below the vignette and one more for leaning around a wall.
#define SIGHT_RANGE 17

/turf
    plane = GROUND_PLANE

// Every object is hidden behind the player unless it chooses another plane.
/obj
    plane = THINGS_PLANE

/mob/player
    plane = PEOPLE_PLANE
    // Draw wall shadows as black tiles, which can then be softened.
    sight = SEE_BLACKNESS

/obj/vision_plane
    screen_loc = "1,1"
    appearance_flags = PLANE_MASTER

/obj/vision_plane/things
    plane = THINGS_PLANE

/obj/vision_plane/things/New()
    ..()
    filters += filter(type = "alpha", render_source = "*vision_things")

/obj/vision_plane/things/effects
    plane = EFFECTS_PLANE
    mouse_opacity = 0

/obj/vision_plane/body_effects
    plane = BODY_EFFECTS_PLANE
    mouse_opacity = 0

// The leading * keeps the mask itself off the screen.
/obj/vision_plane/mask
    plane = THINGS_MASK_PLANE
    mouse_opacity = 0
    render_target = "*vision_things"

// The darkness belongs to the player's own body. Without this, clicking it would
// count as clicking yourself instead of the tile below.
/obj/vision_plane/darkness
    plane = DARKNESS_PLANE
    mouse_opacity = 0

/obj/vision_plane/shadows
    plane = SHADOW_PLANE

/obj/vision_plane/shadows/New()
    ..()
    filters += filter(type = "blur", size = 8)

/client
    var/tmp/list/vision_planes
    var/tmp/image/vision_things
    var/tmp/image/vision_darkness
    var/tmp/vision_angle = 0
    // Person = the image that replaces them for this player only.
    var/tmp/list/faded_people

/client/proc/StartVision()
    StopVision()
    is_blurred = 0
    if(!istype(mob, /mob/player))
        return
    FaceCardinal()
    vision_angle = DirectionAngle(mob.dir)
    vision_darkness = VisionPicture('VisionDarkness.png', DARKNESS_PLANE)
    vision_things = VisionPicture('VisionThings.png', THINGS_MASK_PLANE)
    vision_planes = list(new /obj/vision_plane/things, new /obj/vision_plane/things/effects, new /obj/vision_plane/body_effects, new /obj/vision_plane/mask, new /obj/vision_plane/shadows, new /obj/vision_plane/darkness)
    screen += vision_planes
    images += vision_things
    images += vision_darkness
    UpdateCoverVision()
    faded_people = list()
    UpdateSightOfEveryone()

/client/proc/StopVision()
    if(!vision_darkness)
        return
    screen -= vision_planes
    images -= vision_things
    images -= vision_darkness
    for(var/person in faded_people)
        images -= faded_people[person]
    // The guns in their hands are hidden on their own.
    for(var/mob/player/person in world)
        if(person.held_gun)
            person.held_gun.HideFrom(src, 0)
    vision_planes = null
    vision_things = null
    vision_darkness = null
    faded_people = null
    UpdateCoverVision()

// A 1024 pixel picture, tripled in size and centred on the player's tile.
/client/proc/VisionPicture(picture_file, picture_plane)
    var/image/picture = image(picture_file, mob)
    picture.plane = picture_plane
    picture.pixel_x = -480
    picture.pixel_y = -480
    picture.mouse_opacity = 0
    picture.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
    picture.transform = VisionMatrix(vision_angle)
    return picture

// A diagonal step looks east or west, just like the character's picture.
/client/proc/FaceCardinal()
    if(mob.dir & (mob.dir - 1))
        mob.dir = mob.dir & (EAST | WEST)

// Whoever stands further south is closer to the viewer and covers the others.
/proc/DepthLayer(map_y)
    return 4.9 - map_y * 0.001

// Call this after anything that moves or turns a character.
/mob/player/proc/SightChanged()
    KeepCover()
    UpdateAim()
    layer = BodyLayer()
    // Someone who crawls turns with every step.
    if(IsProne() && !IsLying())
        ShowOffset()
    if(client)
        client.UpdateVision()
    for(var/client/viewer)
        if(viewer != client && viewer.faded_people)
            viewer.UpdateSightOf(src)

/client/proc/UpdateVision()
    if(!mob)
        return
    FaceCardinal()
    if(!vision_darkness)
        return
    var/angle = DirectionAngle(mob.dir)
    if(angle != vision_angle)
        // Switch at once: a spinning view can make players feel sick.
        vision_angle = angle
        vision_darkness.transform = VisionMatrix(angle)
        vision_things.transform = VisionMatrix(angle)
    UpdateSightOfEveryone()

/client/proc/UpdateSightOfEveryone()
    for(var/mob/player/person in world)
        UpdateSightOf(person)

// Fade one person in or out for this player.
/client/proc/UpdateSightOf(mob/player/person)
    if(person == mob || !faded_people)
        return
    var/mob/player/me = mob
    var/sight_level = me.SightLevel(person)
    for(var/obj/effect/effect in person.body_effects)
        effect.HideFrom(src, sight_level != SIGHT_FULL)
    var/image/replacement = faded_people[person]
    if(sight_level == SIGHT_FULL)
        if(replacement)
            images -= replacement
            faded_people -= person
        return
    var/old_alpha = SIGHT_FULL
    var/is_new = !replacement
    if(is_new)
        replacement = image(null, person)
        faded_people[person] = replacement
    else
        old_alpha = replacement.alpha
    // The image takes the person's place, so it has to look like them.
    replacement.appearance = person.appearance
    replacement.dir = person.dir
    replacement.override = 1
    replacement.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
    replacement.alpha = old_alpha
    // Nobody can click or read the name of someone they cannot see.
    replacement.mouse_opacity = sight_level ? 1 : 0
    if(is_new)
        images += replacement
    animate(replacement, alpha = sight_level, time = VISION_FADE_TIME)

// ---- Effects on a character

/obj/effect
    // Client = the empty image that takes the place of this effect for them.
    var/tmp/list/hidden_from

/mob/player
    var/tmp/list/body_effects

// Call this for every effect on a character, in vis_contents or on their tile, for as long as it
// lasts. Whoever wears it always sees it, whichever way they face (Serijas). Everyone else sees
// it only while they see the character fully.
/mob/player/proc/ShowsOnBody(obj/effect/effect, time)
    if(!effect)
        return
    effect.plane = BODY_EFFECTS_PLANE
    if(!body_effects)
        body_effects = list()
    body_effects += effect
    for(var/client/viewer)
        var/mob/player/watcher = viewer.mob
        if(watcher != src && istype(watcher) && viewer.faded_people)
            effect.HideFrom(viewer, watcher.SightLevel(src) != SIGHT_FULL)
    spawn(time)
        if(effect)
            body_effects -= effect
            effect.HideFromNobody()

// Their effects can't end by themselves any more, so they go with them.
/mob/player/Del()
    for(var/obj/effect/effect in body_effects)
        effect.HideFromNobody()
        del(effect)
    ..()

/obj/effect/proc/HideFrom(client/viewer, is_hidden)
    var/image/nothing = hidden_from ? hidden_from[viewer] : null
    if(is_hidden && !nothing)
        nothing = image(null, src)
        nothing.override = 1
        nothing.mouse_opacity = 0
        if(!hidden_from)
            hidden_from = list()
        hidden_from[viewer] = nothing
        viewer.images += nothing
    else if(!is_hidden && nothing)
        viewer.images -= nothing
        hidden_from -= viewer

/obj/effect/proc/HideFromNobody()
    for(var/client/viewer in hidden_from)
        viewer.images -= hidden_from[viewer]
    hidden_from = null

// How well this character sees something, going only by where they are facing.
/mob/player/proc/SightLevel(atom/target)
    if(is_ghosting || target == src)
        return SIGHT_FULL
    var/turf/here = TurfOf(src)
    var/turf/there = TurfOf(target)
    if(!here || !there || here.z != there.z || get_dist(here, there) > SIGHT_RANGE)
        return SIGHT_FULL
    if(IsDugIn())
        return CoverSight(here, there)
    var/across = there.x - here.x
    var/up = there.y - here.y
    // How far the target is behind you, and how far to the side.
    var/behind = 0
    var/aside = 0
    switch(dir)
        if(NORTH)
            behind = -up
            aside = abs(across)
        if(SOUTH)
            behind = up
            aside = abs(across)
        if(EAST)
            behind = -across
            aside = abs(up)
        if(WEST)
            behind = across
            aside = abs(up)
    if(behind <= 0)
        return SIGHT_FULL
    return behind > aside ? SIGHT_NONE : SIGHT_SENSED

// The one rule for "can this character see that?": no wall in between, and not
// behind their back. Use it for anything a player learns with their eyes.
/mob/player/proc/CanSee(atom/target)
    if(target == src)
        return 1
    var/turf/there = TurfOf(target)
    if(!there)
        return 0
    var/turf/from = LooksFrom()
    var/far = max(world.view, get_dist(from, there))
    // Further away only while the view is scrolled there, see Camera.dm.
    if(far > world.view && (!client || !client.ShowsTile(there)))
        return 0
    if(!(there in view(far, from)))
        return 0
    return SightLevel(target) != SIGHT_NONE

// Leaning around a wall, the eyes are beside it.
/mob/player/proc/LooksFrom()
    return is_peeking && peek_side ? get_step(src, peek_side) : src

// Tell everyone who can see this about something it does.
/atom/proc/ShowToWatchers(message, atom/except)
    for(var/mob/player/watcher in viewers(src))
        if(watcher != except && watcher.CanSee(src))
            watcher.ChatLine(message)

/proc/TurfOf(atom/thing)
    while(thing && !isturf(thing))
        thing = thing.loc
    return thing

/proc/VisionMatrix(angle)
    var/matrix/result = matrix()
    result.Scale(3, 3)
    result.Turn(angle)
    return result

// Clockwise from north, in degrees.
/proc/DirectionAngle(direction)
    switch(direction)
        if(EAST)
            return 90
        if(SOUTH)
            return 180
        if(WEST)
            return 270
    return 0

// The one of four directions that points most towards a tile, or 0 for none.
/proc/CardinalToward(atom/center, turf/tile)
    var/across = tile.x - center.x
    var/up = tile.y - center.y
    if(!across && !up)
        return 0
    if(abs(across) > abs(up))
        return across > 0 ? EAST : WEST
    return up > 0 ? NORTH : SOUTH

// The tile under the mouse, worked out from where the camera is.
/client/proc/TileUnderMouse(params)
    var/list/click = params2list(params)
    var/list/axes = splittext("[click["screen-loc"]]", ",")
    var/list/camera = bounds
    if(axes.len != 2 || !mob || !camera || camera.len < 2)
        return null
    var/list/x_parts = splittext(axes[1], ":")
    var/list/y_parts = splittext(axes[2], ":")
    if(x_parts.len != 2 || y_parts.len != 2)
        return null
    var/size = world.icon_size
    var/map_x = camera[1] - 1 + (text2num(x_parts[1]) - 1) * size + text2num(x_parts[2]) - 1
    var/map_y = camera[2] - 1 + (text2num(y_parts[1]) - 1) * size + text2num(y_parts[2]) - 1
    return locate(round(map_x / size) + 1, round(map_y / size) + 1, mob.z)

// Dark frame around the game screen, one tile deep: 90% black at the edge and
// clear on the inside. Vignette.png shows the left edge; the others are turned.
/obj/vignette
    name = " "
    desc = null
    icon = 'Vignette.png'
    plane = VIGNETTE_PLANE
    mouse_opacity = 0
    screen_loc = "WEST,SOUTH to WEST,NORTH"
    var/angle = 0

/obj/vignette/top
    screen_loc = "WEST,NORTH to EAST,NORTH"
    angle = 90

/obj/vignette/right
    screen_loc = "EAST,SOUTH to EAST,NORTH"
    angle = 180

/obj/vignette/bottom
    screen_loc = "WEST,SOUTH to EAST,SOUTH"
    angle = 270

/obj/vignette/New()
    ..()
    if(angle)
        transform = turn(matrix(), angle)

/client
    var/tmp/list/vignette

/client/proc/ShowVignette()
    if(vignette)
        return
    vignette = list(new /obj/vignette, new /obj/vignette/top, new /obj/vignette/right, new /obj/vignette/bottom)
    screen += vignette

// Film grain: FilmGrain.dmi loops through 8 sheets of fine noise. The player's
// own computer plays it, so it costs the server nothing after joining.
// Dark specks lie on top of everything and cannot be seen on black. Bright ones
// lie below the darkness and wall shadows, which dim them like the world. That
// comes close to an overlay blend: both in the light, neither in the black.
#define GRAIN_OFF 0
#define GRAIN_SUBTLE 1
#define GRAIN_MEDIUM 2
#define GRAIN_STRONG 3

// Fine-tunes all levels together. 100 is the most FilmGrain.dmi can show.
#define GRAIN_PERCENT 50

/obj/vision_plane/dark_grain
    plane = DARK_GRAIN_PLANE
    mouse_opacity = 0

/obj/vision_plane/bright_grain
    plane = BRIGHT_GRAIN_PLANE
    mouse_opacity = 0

/client
    // The player's choice, saved with the interface preferences.
    var/tmp/film_grain = GRAIN_SUBTLE
    var/tmp/list/grain_planes
    var/tmp/list/grain_pictures

/client/proc/ApplyFilmGrain()
    if(grain_pictures)
        images -= grain_pictures
        screen -= grain_planes
        grain_pictures = null
        grain_planes = null
    if(film_grain == GRAIN_OFF || !istype(mob, /mob/player))
        return
    // The pictures are drawn at full strength; their planes tone them down.
    var/strength = 70
    if(film_grain == GRAIN_MEDIUM)
        strength = 128
    else if(film_grain == GRAIN_STRONG)
        strength = 255
    grain_planes = list(new /obj/vision_plane/dark_grain, new /obj/vision_plane/bright_grain)
    for(var/obj/vision_plane/grain_plane in grain_planes)
        grain_plane.alpha = round(strength * GRAIN_PERCENT / 100)
    grain_pictures = list(GrainPicture("dark", DARK_GRAIN_PLANE), GrainPicture("bright", BRIGHT_GRAIN_PLANE))
    screen += grain_planes
    images += grain_pictures

// 6 x 6 sheets of 256 pixels, centred on the player like the darkness.
/client/proc/GrainPicture(state, picture_plane)
    var/image/picture = image(null, mob)
    picture.plane = picture_plane
    picture.mouse_opacity = 0
    picture.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
    for(var/column in 0 to 5)
        for(var/row in 0 to 5)
            var/image/sheet = image('FilmGrain.dmi', state)
            sheet.pixel_x = column * 256 - 736
            sheet.pixel_y = row * 256 - 736
            picture.overlays += sheet
    return picture
