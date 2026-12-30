// What a player sees of a fight. Included by Combat.dm.
//
//   The reticle takes the place of the mouse pointer while a gun is drawn. It opens
//   as the Precision sinks, tiny at 100% and widest at 0%, like the crosshair in
//   TargetMark.dm (Serijas). It is steady at the size for the Precision, on and off a person.
//   Only a shot snaps it to a size for its result for a moment, like that crosshair (Serijas).
//   While a gun is drawn, it falls from RETICLE_OPEN into place, and holstering opens it again
//   and fades it out (Serijas). So it has settled when the gun can fire, see DrawGun().
//   The pictures are reticle\Reticle0.dmi to Reticle18.dmi, from Tools\draw_combat.py.
//   Suppression takes the color out of the world, and dying turns it black.

#include "PointerSway.dm"
#include "Camera.dm"
#include "AimHold.dm"
#include "Radial.dm"

#define RETICLE_LAST 15
// A bit wider than at 0% Precision, only for drawing and holstering.
#define RETICLE_OPEN 18
// It fades out in this many steps. Each one needs its own pictures.
#define RETICLE_FADES 4
// Above 1, the sizes differ more at a low Precision, where most characters are.
#define RETICLE_CURVE 1.5
// The size it snaps to after a critical hit, a hit, a graze and a miss.
#define RETICLE_CRIT 0
#define RETICLE_HIT 3
#define RETICLE_GRAZE 11
#define RETICLE_MISS 15
// Tenths of a second it stays there, and then halfway back. Together they have to be
// shorter than the 2 between the shots of an Avenger.
#define RETICLE_HOLD 0.8
#define RETICLE_SETTLE 0.4

/obj/effect/hud
    plane = HUD_PLANE
    mouse_opacity = 0
    // Suppression must not make the bars grey.
    appearance_flags = NO_CLIENT_COLOR

/obj/effect/hud/blackout
    plane = BLACKOUT_PLANE
    icon = 'HudBar.png'
    screen_loc = "CENTER,CENTER"
    color = "#000000"
    alpha = 0

/obj/effect/hud/blackout/New()
    ..()
    transform = matrix(40, 0, 0, 0, 400, 0)

/client
    // Name = object, or null outside the game.
    var/tmp/list/combat_hud
    var/tmp/shown_suppression = 0
    var/tmp/image/cover_vision

// Called when the player gets a body, also after a reconnect.
/client/proc/StartCombatView()
    EndCombatView()
    combat_hud = list(
        "mouse_floor" = new /obj/effect/hud/mouse_floor,
        "blackout" = new /obj/effect/hud/blackout,
        "stance" = new /obj/effect/hud/stance,
        "held_reticle" = new /obj/effect/hud/held_reticle)
    for(var/part in combat_hud)
        screen += combat_hud[part]
    ShowBlackout(0)
    UpdateReticle()
    ColorStance()
    UpdateStance()

/client/proc/EndCombatView()
    reticle_move = 0
    is_aim_held = 0
    is_aim_apart = 0
    RemoveRadial()
    RemoveMark()
    CloseSearch()
    StopDragging()
    // The panel may be a new page afterwards.
    hovered_part = ""
    if(!combat_hud)
        return
    for(var/part in combat_hud)
        screen -= combat_hud[part]
    combat_hud = null
    ResetView()
    shown_suppression = 0
    color = null
    UpdateReticle()

// ---- Suppression and unconsciousness

/client/proc/ShowSuppression(amount)
    amount = round(amount, 2)
    if(amount == shown_suppression)
        return
    if(!color)
        color = GreyMatrix(0)
    shown_suppression = amount
    animate(src, color = GreyMatrix(amount / 100), time = 4)

// 0 leaves all colors, 1 leaves only their brightness.
/proc/GreyMatrix(amount)
    var/keep = 1 - amount
    var/r = 0.3 * amount
    var/g = 0.59 * amount
    var/b = 0.11 * amount
    return list(r + keep, r, r, g, g + keep, g, b, b, b + keep)

/client/proc/ShowBlackout(time = 8)
    var/mob/player/player = mob
    if(!combat_hud || !istype(player))
        return
    var/obj/effect/hud/blackout = combat_hud["blackout"]
    var/darkness = 0
    if(player.IsDown())
        darkness = player.IsDead() ? 200 : 235
    animate(blackout, alpha = darkness, time = time)

// ---- Solid cover hides everything beyond it. VisionCover.png works like
// VisionDarkness.png, on top of it.

/client/proc/UpdateCoverVision()
    if(cover_vision)
        images -= cover_vision
        cover_vision = null
    var/mob/player/player = mob
    // StartVision() comes back here.
    if(!vision_darkness || !istype(player) || !player.IsDugIn() || !player.cover_thing || player.cover_thing.cover_value < COVER_SOLID)
        return
    cover_vision = VisionPicture('VisionCover.png', DARKNESS_PLANE)
    cover_vision.transform = VisionMatrix(DirectionAngle(turn(player.cover_dir, 180)))
    images += cover_vision

// ---- The reticle

/client
    // The size on screen now, or -1 for the normal pointer.
    var/tmp/reticle_size = -1
    // The number of the last snap while it lasts, or 0.
    var/tmp/reticle_snap = 0
    var/tmp/last_reticle_snap = 0
    // How far it has faded out, from 0 to RETICLE_FADES.
    var/tmp/reticle_fade = 0
    // The number of the last move while a gun is drawn or holstered, or 0.
    var/tmp/reticle_move = 0
    var/tmp/last_reticle_move = 0

// The pictures are colored like the pointer, see Pointer.dm. Made once per color and place.
/proc/ReticlePicture(size, color, right = 0, up = 0, fade = 0)
    var/static/list/files = list(
        'reticle/Reticle0.dmi', 'reticle/Reticle1.dmi', 'reticle/Reticle2.dmi', 'reticle/Reticle3.dmi', 'reticle/Reticle4.dmi',
        'reticle/Reticle5.dmi', 'reticle/Reticle6.dmi', 'reticle/Reticle7.dmi', 'reticle/Reticle8.dmi', 'reticle/Reticle9.dmi',
        'reticle/Reticle10.dmi', 'reticle/Reticle11.dmi', 'reticle/Reticle12.dmi', 'reticle/Reticle13.dmi', 'reticle/Reticle14.dmi',
        'reticle/Reticle15.dmi', 'reticle/Reticle16.dmi', 'reticle/Reticle17.dmi', 'reticle/Reticle18.dmi')
    // Empty pictures with the click point SWAY_ROOM pixels from the middle, for a reticle thrown
    // far to that side. A click point can't be moved from here, and larger pictures lose it.
    var/static/list/spaces = list(
        "[NORTH]" = 'reticle/SpaceNorth.dmi', "[SOUTH]" = 'reticle/SpaceSouth.dmi',
        "[EAST]" = 'reticle/SpaceEast.dmi', "[WEST]" = 'reticle/SpaceWest.dmi',
        "[NORTHEAST]" = 'reticle/SpaceNorthEast.dmi', "[NORTHWEST]" = 'reticle/SpaceNorthWest.dmi',
        "[SOUTHEAST]" = 'reticle/SpaceSouthEast.dmi', "[SOUTHWEST]" = 'reticle/SpaceSouthWest.dmi')
    var/static/list/finished = list()
    var/id = "[size] [color] [right] [up] [fade]"
    if(!finished[id])
        var/icon/picture = icon(files[size + 1])
        picture.MapColors(color, MixColors(color, "#FFFFFF", 0.84), MixColors(color, "#000000", 0.84), "#000000")
        if(fade)
            picture.Blend(rgb(255, 255, 255, round(255 * (RETICLE_FADES - fade) / RETICLE_FADES, 1)), ICON_MULTIPLY)
        var/far = 0
        if(abs(right) > SWAY_SMALL)
            far |= right > 0 ? EAST : WEST
            right -= right > 0 ? SWAY_ROOM : -SWAY_ROOM
        if(abs(up) > SWAY_SMALL)
            far |= up > 0 ? NORTH : SOUTH
            up -= up > 0 ? SWAY_ROOM : -SWAY_ROOM
        // The click point stays where the real mouse is.
        if(right)
            picture.Shift(right > 0 ? EAST : WEST, abs(right))
        if(up)
            picture.Shift(up > 0 ? NORTH : SOUTH, abs(up))
        if(far)
            var/icon/space = icon(spaces["[far]"])
            space.Blend(picture, ICON_OVERLAY)
            picture = space
        finished[id] = fcopy_rsc(picture)
    return finished[id]

// From 0 to RETICLE_LAST. Only by Precision, so hovering someone never changes it.
/mob/player/proc/ReticleSize()
    return round(RETICLE_LAST * ((100 - PrecisionNow()) / 100) ** RETICLE_CURVE, 1)

/client/proc/UpdateReticle()
    KeepViewMoving()
    // MoveReticle() has it until the gun is ready or put away.
    if(reticle_move)
        return
    var/mob/player/player = mob
    var/size = -1
    if(combat_hud && istype(player) && player.HoldsGun() && !HidesReticle())
        size = player.ReticleSize()
        // The end of the snap comes back here.
        if(reticle_snap && reticle_size >= 0)
            return
    SetReticle(size)

/client/proc/SetReticle(size, fade = 0)
    if(size == reticle_size && fade == reticle_fade)
        return
    reticle_size = size
    reticle_fade = fade
    if(size < 0)
        // Makes the normal pointer again.
        pointer_color = null
        ApplyPointer()
        ShowHeldReticle()
    else
        ShowReticle()

// Called when a gun is being drawn or holstered, with the tenths of a second that takes.
/client/proc/MoveReticle(is_drawing, time)
    if(!is_drawing && reticle_size < 0)
        return
    var/number = ++last_reticle_move
    reticle_move = number
    reticle_snap = 0
    var/start = world.time
    var/first = is_drawing ? RETICLE_OPEN : reticle_size
    spawn(0)
        // EndReticleMove() ends it. The limit is for a character that is gone.
        while(reticle_move == number && world.time <= start + time + 5)
            var/mob/player/player = mob
            var/share = min(1, (world.time - start) / time)
            if(!combat_hud || !istype(player) || HidesReticle())
                SetReticle(-1)
            else if(is_drawing)
                // A little faster at first, and it only settles at the very end.
                SetReticle(round(first + (player.ReticleSize() - first) * (1 - (1 - share) ** 1.3), 1))
            else if(share >= 1)
                SetReticle(-1)
            else
                SetReticle(round(first + (RETICLE_OPEN - first) * share, 1), round(share * RETICLE_FADES))
            sleep(world.tick_lag)
        if(reticle_move == number)
            EndReticleMove()

/client/proc/EndReticleMove()
    reticle_move = 0
    UpdateReticle()

// Every shot calls it, with the result of ShotFactor(). A shot at nobody looks like a miss.
/client/proc/SnapReticle(mob/player/person, factor)
    var/mob/player/player = mob
    if(reticle_size < 0 || !istype(player))
        return
    var/size = !person || !factor ? RETICLE_MISS : factor > 1 ? RETICLE_CRIT : factor < 1 ? RETICLE_GRAZE : RETICLE_HIT
    var/number = ++last_reticle_snap
    reticle_snap = number
    SetReticle(size)
    spawn(RETICLE_HOLD)
        // A newer shot has its own, and without a gun the normal pointer is back.
        if(reticle_snap == number && reticle_size >= 0)
            SetReticle(round((size + player.ReticleSize()) / 2, 1))
            sleep(RETICLE_SETTLE)
        if(reticle_snap == number)
            reticle_snap = 0
            UpdateReticle()

/client/proc/ShowReticle()
    ShowHeldReticle()
    if(is_aim_held)
        return
    // Never two reticles, see AimHold.dm.
    mouse_pointer_icon = is_aim_apart ? EmptyPointer() : ReticlePicture(reticle_size, style["pointer"], sway_x, sway_y, reticle_fade)
