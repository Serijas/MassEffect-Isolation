// What a player sees of the part they aim at. Included by Combat.dm.
//
//   Hovering   With the mouse on a part of someone and a gun in the hand, that part lights up
//              a little on the figure in the inventory panel, like when pointing at the
//              figure itself (Serijas). The page only hears about changes.
//   Shooting   A crosshair turns by 45 degrees while it shrinks onto the part, then glows red
//              as long as the fire goes on (Serijas). Only the shooter sees it. It takes the
//              accent color of the interface style until it is red. The size
//              shows the Precision, tiny at 100% and larger at 0%, and every shot snaps it to
//              a size for the result of its roll and shakes it once (Serijas). The number of
//              the roll itself would mislead, because a low one is a hit.
//
// Tools\make_target_mark.py draws TargetMark.dmi.

// Above the darkness, so it is as bright everywhere.
#define MARK_PLANE 30
#define MARK_RED "#FF2018"
// How large it is at first, and the tenths of a second until it is on the part.
#define MARK_STARTS 1.8
#define MARK_SHRINKS 3
// The glow gets brighter and darker again within twice this time. Never more than three
// times a second, see the alarm in the handover.
#define MARK_PULSE 5
// Its size at 100% and at 0% Precision. 1 is a circle of 21 pixels.
#define MARK_STEADY 0.5
#define MARK_UNSTEADY 1.7
// The size it snaps to after a critical hit, a hit, a graze and a miss.
#define MARK_CRIT 0.4
#define MARK_HIT 0.75
#define MARK_GRAZE 1.4
#define MARK_MISS 2.1
// Tenths of a second to snap there and to go back. Together with the shake it has to be
// shorter than the 2 between the shots of an Avenger.
#define MARK_SNAP 0.4
#define MARK_SETTLE 1
// The shake: pixels to one side, and the time of each of its three moves.
#define MARK_SHAKE 3
#define MARK_SHAKE_STEP 0.4
// The fire is over this long after a gun could have shot again.
#define MARK_STAYS 4

/client
    var/tmp/hovered_part = ""
    var/tmp/mob/player/marked_person
    var/tmp/marked_part
    var/tmp/marked_until = 0
    // No other change of the size before this time.
    var/tmp/mark_busy_until = 0
    // The size it rests at.
    var/tmp/mark_size = 1
    var/tmp/image/mark_lines
    var/tmp/image/mark_glow

// ---- Hovering. Called when the mouse or someone moves.

/client/proc/UpdateHover()
    var/mob/player/player = mob
    if(!istype(player) || !gear_ready)
        return
    var/part = (gear_open && player.HoldsGun() && !context_entries) ? player.PartBelowMouse() : null
    part = part || ""
    if(part == hovered_part)
        return
    hovered_part = part
    src << output(part, "gearbrowser:setHover")

// ---- Shooting

// Every shot at this person calls it, with the result of ShotFactor().
/client/proc/MarkTarget(mob/player/person, part, wait, factor)
    marked_until = world.time + max(wait, MARK_SHRINKS) + MARK_STAYS
    if(mark_lines && person == marked_person && part == marked_part)
        PlaceMark()
        ShakeMark()
        SnapMark(factor)
        return
    RemoveMark()
    marked_person = person
    marked_part = part
    mark_size = RestingSize()
    mark_busy_until = world.time + MARK_SHRINKS + MARK_SNAP + MARK_SETTLE
    mark_glow = MarkPicture("glow", person)
    mark_lines = MarkPicture("mark", person)
    PlaceMark(1)
    var/image/lines = mark_lines
    var/image/glow = mark_glow
    lines.color = style["accent"]
    lines.alpha = 60
    lines.transform = turn(matrix() * MARK_STARTS, -45)
    glow.color = MARK_RED
    glow.alpha = 0
    glow.transform = matrix() * mark_size
    images += list(glow, lines)
    // Onto the part, then red with the snap of this first shot.
    animate(lines, transform = matrix() * mark_size, alpha = 255, time = MARK_SHRINKS, easing = SINE_EASING | EASE_OUT)
    animate(transform = matrix() * ResultSize(factor), color = MARK_RED, time = MARK_SNAP)
    animate(transform = matrix() * mark_size, time = MARK_SETTLE)
    ShakeMark()
    spawn(MARK_SHRINKS)
        if(lines == mark_lines)
            animate(glow, alpha = 230, time = MARK_PULSE, loop = -1, easing = SINE_EASING, flags = ANIMATION_PARALLEL)
            animate(alpha = 110, time = MARK_PULSE, easing = SINE_EASING)

/client/proc/RestingSize()
    var/mob/player/player = mob
    return MARK_UNSTEADY + (MARK_STEADY - MARK_UNSTEADY) * player.PrecisionNow(marked_person) / 100

/proc/ResultSize(factor)
    if(!factor)
        return MARK_MISS
    return factor > 1 ? MARK_CRIT : factor < 1 ? MARK_GRAZE : MARK_HIT

// Shows the result of a shot for a moment.
/client/proc/SnapMark(factor)
    if(world.time < mark_busy_until)
        return
    mark_size = RestingSize()
    mark_busy_until = world.time + MARK_SNAP + MARK_SETTLE
    for(var/image/picture in list(mark_lines, mark_glow))
        animate(picture, transform = matrix() * ResultSize(factor), time = MARK_SNAP, flags = ANIMATION_PARALLEL)
        animate(transform = matrix() * mark_size, time = MARK_SETTLE)

// Follows the Precision between the shots.
/client/proc/RestMark()
    var/size = RestingSize()
    if(size == mark_size || world.time < mark_busy_until)
        return
    mark_size = size
    for(var/image/picture in list(mark_lines, mark_glow))
        animate(picture, transform = matrix() * size, time = 2, flags = ANIMATION_PARALLEL)

// One kick to a random side, back past the middle and to rest. It runs beside the other
// animations and moves nothing they use.
/client/proc/ShakeMark()
    var/angle = rand(0, 359)
    var/aside = round(cos(angle) * MARK_SHAKE, 1)
    var/up = round(sin(angle) * MARK_SHAKE, 1)
    for(var/image/picture in list(mark_lines, mark_glow))
        animate(picture, pixel_w = aside, pixel_z = up, time = MARK_SHAKE_STEP, flags = ANIMATION_PARALLEL)
        animate(pixel_w = -round(aside / 2, 1), pixel_z = -round(up / 2, 1), time = MARK_SHAKE_STEP)
        animate(pixel_w = 0, pixel_z = 0, time = MARK_SHAKE_STEP)

/client/proc/MarkPicture(state, mob/player/person)
    var/image/picture = image('TargetMark.dmi', person, state)
    picture.plane = MARK_PLANE
    picture.mouse_opacity = 0
    picture.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM | NO_CLIENT_COLOR
    return picture

// Where shots at this part land. Someone who stands can be moved within the tile.
/client/proc/PlaceMark(at_once = 0)
    var/list/heights = ShotHeights()
    var/list/range = heights[marked_part]
    var/list/spot = marked_person.HitSpot(PercentHeight(round((range[1] + range[2]) / 2, 1)), marked_part)
    var/place_x = spot[1]
    var/place_y = spot[2]
    if(!marked_person.IsFlat())
        place_x += marked_person.shuffle_x + marked_person.cover_x
        place_y += marked_person.shuffle_y + marked_person.cover_y
    for(var/image/picture in list(mark_lines, mark_glow))
        if(at_once)
            picture.pixel_x = place_x
            picture.pixel_y = place_y
        else if(picture.pixel_x != place_x || picture.pixel_y != place_y)
            animate(picture, pixel_x = place_x, pixel_y = place_y, time = 1, flags = ANIMATION_PARALLEL)

// Called by CombatTick().
/client/proc/UpdateMark()
    if(!mark_lines)
        return
    var/mob/player/player = mob
    if(!marked_person || !istype(player) || !player.HoldsGun() || !player.CanSee(marked_person) || world.time > marked_until)
        RemoveMark()
        return
    PlaceMark()
    RestMark()

/client/proc/RemoveMark()
    if(!mark_lines)
        return
    var/list/old = list(mark_lines, mark_glow)
    mark_lines = null
    mark_glow = null
    marked_person = null
    for(var/image/picture in old)
        animate(picture, alpha = 0, time = 3)
    spawn(4)
        images -= old
