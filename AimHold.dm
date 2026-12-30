// The radial menu holds the aim where it is, see Radial.dm. Included by CombatHud.dm.
//
// While it is open, the reticle stays at its place on the screen, and with it the aim and the
// view (Serijas). The mouse is free then: the normal pointer is back for the menus, the panels
// and things on the floor, and it never shoots. Fire that was going on goes on.
//
// Nothing can move or hold the real mouse from here. So mouse_x and mouse_y, which everything
// about aiming goes by, just stop following it, and the reticle is drawn as a thing on the
// screen instead of as the pointer.
//
// Closing it with a gun in the hand does not bring the aim to the mouse, or it would jump. The
// reticle stays where it was, and the hand goes on from there (Serijas): the aim is apart from
// the real mouse, every move of the hand moves both, and the real pointer is an empty picture.
// The aim is a little faster or slower than the hand, whichever brings the two together, so they
// meet while the player aims and stay together. Nothing moves while the hand is still. Whatever
// a click is meant for goes by the reticle meanwhile, see ThingAtAim() in Pickup.dm.
//
// Without a gun there is nothing to aim, and closing brings the aim to the mouse.

// Half the size of the reticle pictures.
#define RETICLE_MIDDLE 64
// How far the aim goes while it is apart, in percent of the way of the hand: when it has to be
// faster to meet the hand, and when it has to be slower.
#define AIM_FAST_LEAST 125
#define AIM_FAST_MOST 200
#define AIM_SLOW_LEAST 50
#define AIM_SLOW_MOST 75

/client
    var/tmp/is_aim_held = 0
    // Where the real mouse is, like mouse_x and mouse_y in Weapons.dm.
    var/tmp/hand_x
    var/tmp/hand_y
    // When the mouse left something on the map, until it is on the next thing.
    var/tmp/hand_left
    // The aim is not at the real mouse. Set when the radial menu opens, for when it closes.
    var/tmp/is_aim_apart = 0
    // Moves of the hand count from the first place it is at after closing or after a panel.
    var/tmp/is_aim_anchored = 0
    // What the last moves left over, in hundredths of a pixel.
    var/tmp/aim_rest_x = 0
    var/tmp/aim_rest_y = 0

/obj/effect/hud/held_reticle
    screen_loc = "1,1"
    alpha = 0

/client/proc/CheckAimHold(is_held)
    if(is_held == is_aim_held || !combat_hud)
        return
    if(is_held)
        // It can still be apart from the last time.
        is_aim_apart = is_aim_apart || MayAimApart()
    else
        is_aim_anchored = 0
        aim_rest_x = 0
        aim_rest_y = 0
        if(is_aim_apart && IsHandAtAim())
            is_aim_apart = 0
    is_aim_held = is_held
    // Asks for the zoom of the map, which the size of the reticle needs.
    next_zoom_check = 0
    CheckZoom()
    // Makes the pointer again, the normal one or the reticle.
    pointer_color = null
    ApplyPointer()
    ShowHeldReticle()
    UpdateReticle()
    if(!is_held && !is_aim_apart)
        AimAtHand()

// The aim follows the real mouse.
/client/proc/AimAtHand()
    if(isnull(hand_x) || !istype(mob, /mob/player))
        return
    mouse_x = hand_x
    mouse_y = hand_y
    AimMoved()

/client/proc/AimMoved()
    var/mob/player/player = mob
    if(!istype(player))
        return
    player.UpdateAim()
    player.MouseMoved()
    KeepViewMoving()

// ---- The aim apart from the hand

// Only with a gun in the hand, or one that is being changed.
/client/proc/MayAimApart()
    var/mob/player/player = mob
    if(isnull(mouse_x) || !istype(player))
        return 0
    return player.HoldsGun() || (player.CanAct() && (player.work == "DRAWING" || player.work == "HOLSTERING"))

// Does the player see the reticle there now? A menu, typing or changing the gun shows the normal
// pointer, and then everything goes by that one.
/client/proc/IsReticleApart()
    return is_aim_apart && !is_aim_held && reticle_size >= 0

// Is the mouse over a panel? From one thing on the map to the next it is only gone for a moment.
/client/proc/IsHandAway()
    return !isnull(hand_left) && world.time > hand_left + world.tick_lag

/client/proc/IsHandAtAim()
    return !IsHandAway() && !isnull(hand_x) && abs(mouse_x - hand_x) <= 1 && abs(mouse_y - hand_y) <= 1

// Called by NoteMouse(), with the place where the hand was before.
/client/proc/FollowHand(from_x, from_y)
    if(is_aim_anchored)
        var/list/tiles = ViewTiles()
        var/list/across = AimStep(mouse_x, from_x, hand_x, tiles[1] * world.icon_size, aim_rest_x)
        var/list/up = AimStep(mouse_y, from_y, hand_y, tiles[2] * world.icon_size, aim_rest_y)
        mouse_x = across[1]
        aim_rest_x = across[2]
        mouse_y = up[1]
        aim_rest_y = up[2]
    is_aim_anchored = 1
    if(IsHandAtAim())
        EndAimApart()
        return
    CheckZoom()
    ShowHeldReticle()
    AimMoved()

// One move of the hand along one side of the screen, which has this many pixels. Returns the new
// place of the aim and the new rest. At the right speed both would be at the edge at the same
// time, so the aim always comes closer to the hand and never goes past it.
/proc/AimStep(aim, was, now, size, rest)
    if(aim == was)
        return list(now, 0)
    if(now == was)
        return list(aim, rest)
    var/edge = now > was ? size : 1
    var/aim_way = abs(edge - aim)
    var/hand_way = abs(edge - was)
    var/share = hand_way ? round(100 * aim_way / hand_way, 1) : AIM_FAST_MOST
    if(aim_way > hand_way)
        share = max(AIM_FAST_LEAST, min(share, AIM_FAST_MOST))
    else
        share = max(AIM_SLOW_LEAST, min(share, AIM_SLOW_MOST))
    var/whole = aim * 100 + rest + (now - was) * share
    var/place = round(whole / 100, 1)
    if((place - now) * (aim - was) <= 0)
        return list(now, 0)
    if(place < 1 || place > size)
        return list(max(1, min(place, size)), 0)
    return list(place, whole - place * 100)

// Called by CombatTick() and after a gun was handled, because guns get holstered and people fall.
/client/proc/CheckAimApart()
    if(is_aim_apart && !is_aim_held && !MayAimApart())
        EndAimApart()

// The pointer is the reticle again, or the normal one without a gun.
/client/proc/EndAimApart()
    is_aim_apart = 0
    if(reticle_size >= 0)
        ShowReticle()
    else
        ShowHeldReticle()
    AimAtHand()

// The pointer over the map while the reticle is drawn somewhere else. It must never be completely
// clear: Windows then takes it for a picture without transparency and draws a black block. So one
// pixel at its tip is there, but so faint that nobody sees it.
/proc/EmptyPointer()
    var/static/empty
    if(!empty)
        // Made of the normal pointer, so it has the same states and click point.
        var/icon/picture = icon('Pointer.dmi')
        picture.Blend(rgb(255, 255, 255, 0), ICON_MULTIPLY)
        picture.DrawBox(rgb(128, 128, 128, 1), 7, 27)
        empty = fcopy_rsc(picture)
    return empty

// The place of a click on a thing on the floor, on the map: below the pointer that the
// player sees. That is the real mouse, also while the aim is held.
/client/proc/FreeHandPlace()
    if(IsReticleApart())
        return HandPlace()
    var/list/camera = bounds
    if(isnull(hand_x) || !camera || camera.len < 2)
        return null
    return list(camera[1] - 1 + hand_x, camera[2] - 1 + hand_y)

// A menu or typing brings the normal pointer back. While the aim is held it already is.
/client/proc/HidesReticle()
    return !is_aim_held && (context_entries || is_typing)

/client/proc/ShowHeldReticle()
    if(!combat_hud)
        return
    var/obj/effect/hud/reticle = combat_hud["held_reticle"]
    if((!is_aim_held && !is_aim_apart) || reticle_size < 0 || isnull(mouse_x))
        reticle.alpha = 0
        return
    reticle.icon = ReticlePicture(reticle_size, style["pointer"], 0, 0, reticle_fade)
    // The map grows with the window, but the pointer does not. Moved by the transform, because
    // a screen_loc beyond the edge would make the whole screen larger.
    var/matrix/shape = matrix()
    shape.Scale(1 / map_zoom)
    shape.Translate(mouse_x + sway_x / map_zoom - RETICLE_MIDDLE, mouse_y + sway_y / map_zoom - RETICLE_MIDDLE)
    reticle.transform = shape
    reticle.alpha = 255
