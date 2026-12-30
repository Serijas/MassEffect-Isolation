// The gun in the hands of a character. Included by Weapons.dm.
//
// A drawn gun is held in front of the character, whichever way they face, and shots leave its
// muzzle (Serijas). It follows the reticle up to HELD_CONE degrees to both sides. Beyond, it
// stays there until the character turns, and firing always turns them. With the mouse on the
// character themselves it is centered. In cover nobody turns, so there the gun goes all around.
//
// Facing north the body hides the gun, so it is held up and shows above the head or beside it.
// Its shots begin there too, so none of them is ever drawn over the shooter.
//
// The pictures are HeldWeapons.dmi, made by Tools\draw_held_weapons.py: one state for each model
// and angle. That way they stay sharp, a picture turned by the game would not.
//
// This is only what it looks like. What a shot hits is worked out from the tile, see TraceShot().

#define HELD_CONE 45
// Degrees from one picture to the next.
#define HELD_STEP 5
// The gun turns around this place, in pixels above the middle of the tile, on a body of normal
// height.
#define HELD_HEIGHT 48
// On someone who lies, it is held this far ahead of the middle of the tile, beyond the head.
#define HELD_PRONE 40
// Pixels between that place and the mouse: up to the first one the gun is centered, and from the
// second one on it points exactly at the mouse.
#define HELD_STILL 36
#define HELD_FOLLOWS 60
// At a corner of a wall, blind shots leave this far beside the character.
#define HELD_CORNER 28
// Tenths of a second the gun stays out to the side after a shot past something in the way.
#define HELD_LEANS 4
// From the lower left corner of the picture to the place it turns around, less half a tile.
#define HELD_MIDDLE 16

/obj/effect/held_gun
    name = "gun"
    icon = 'HeldWeapons.dmi'
    plane = PEOPLE_PLANE
    // Never in the way of a click.
    mouse_opacity = 0

/mob/player
    var/tmp/obj/effect/held_gun/held_gun
    // The way the gun points, and the degrees beside it, clockwise.
    var/tmp/held_dir = SOUTH
    var/tmp/held_angle = 0
    // The end of the barrel, in pixels from the middle of the tile, on a body that is not moved.
    var/tmp/muzzle_x = 0
    var/tmp/muzzle_y = 0
    var/tmp/held_lean_until = 0

// Shows, turns or removes the gun. Can be called at any time, and often.
/mob/player/proc/ShowHeldGun()
    if(!HoldsGun())
        RemoveHeldGun()
        return
    if(!held_gun)
        held_gun = new
        vis_contents += held_gun
        // With these, UpdateSightOf() hides it from everyone who does not see the character.
        if(!body_effects)
            body_effects = list()
        body_effects += held_gun
        for(var/client/viewer)
            var/mob/player/watcher = viewer.mob
            if(watcher != src && istype(watcher) && viewer.faded_people)
                held_gun.HideFrom(viewer, watcher.SightLevel(src) != SIGHT_FULL)
    var/is_flat = IsFlat()
    held_dir = HeldDirection()
    held_angle = HeldAngle(is_flat)
    // Out to the side, like the shot.
    var/place_x = 0
    var/place_y = is_flat ? 0 : HeightOnBody(HELD_HEIGHT)
    if(LeansAround())
        if(!is_peeking)
            var/side = CornerSide()
            // Lower, with a stretched arm.
            place_y -= 16
            place_x += side == EAST ? HELD_CORNER : side == WEST ? -HELD_CORNER : 0
            place_y += side == NORTH ? HELD_CORNER : side == SOUTH ? -HELD_CORNER : 0
    else if(world.time < held_lean_until)
        place_x += lean_x
        place_y += lean_y
    var/angle = DirectionAngle(held_dir) + held_angle
    var/ahead = is_flat ? HELD_PRONE : HeldAhead()
    var/far = ahead + weapon.held_reach[held_dir == NORTH ? 2 : held_dir == SOUTH ? 3 : 1]
    muzzle_x = round(place_x + sin(angle) * far, 1)
    muzzle_y = round(place_y + cos(angle) * far, 1)
    // Whoever lies has a turned picture, and the gun must not turn with it. The color is that of
    // the skin.
    held_gun.appearance_flags = RESET_COLOR | (is_flat ? RESET_TRANSFORM : 0)
    held_gun.icon_state = "[weapon.icon_state]_[held_angle]"
    held_gun.dir = held_dir
    held_gun.pixel_x = round(place_x + sin(angle) * ahead, 1) - HELD_MIDDLE
    held_gun.pixel_y = round(place_y + cos(angle) * ahead, 1) - HELD_MIDDLE
    if(held_dir == NORTH)
        GoBehind(held_gun, -2)
    else
        // Over the body, and like it behind whoever stands further south.
        held_gun.vis_flags = 0
        held_gun.plane = FLOAT_PLANE
        held_gun.layer = FLOAT_LAYER

// Behind the body and what it wears, but at the depth of the character for everyone else. Only this
// works for something in vis_contents, slightly lower layers have no effect there. The order is
// that among such things, from -1 for the front one.
/proc/GoBehind(obj/effect/effect, order)
    effect.vis_flags = VIS_UNDERLAY
    effect.plane = FLOAT_PLANE
    effect.layer = order

/mob/player/proc/RemoveHeldGun()
    if(!held_gun)
        return
    vis_contents -= held_gun
    body_effects -= held_gun
    held_gun.HideFromNobody()
    del(held_gun)

// How far in front of the character the gun is held. Facing north it is held up, and less so
// beside the head.
/mob/player/proc/HeldAhead()
    if(held_dir == NORTH)
        return 36 - 18 * abs(held_angle) / HELD_CONE
    return held_dir == SOUTH ? -4 : 10

/mob/player/proc/HeldDirection()
    if(IsDugIn() && client && !isnull(client.mouse_x))
        return AngleDirection(aim_angle)
    return (dir & (dir - 1)) ? dir & (EAST | WEST) : dir

// The degrees beside held_dir, from -HELD_CONE to HELD_CONE.
/mob/player/proc/HeldAngle(is_flat)
    var/ahead = DirectionAngle(held_dir)
    var/share = 1
    var/angle = aim_angle
    if(client)
        // The place below the reticle, from where the gun is drawn.
        var/list/place = client.MousePlace()
        if(!place)
            return 0
        var/list/body = ShownOffset()
        var/across = place[1] - (x - 0.5) * world.icon_size - body[1]
        var/up = place[2] - (y - 0.5) * world.icon_size - body[2] - (is_flat ? 0 : HeightOnBody(HELD_HEIGHT))
        angle = AngleTo(across, up)
        share = max(0, min((sqrt(across ** 2 + up ** 2) - HELD_STILL) / (HELD_FOLLOWS - HELD_STILL), 1))
    // From -180 to 180.
    var/beside = ((angle - ahead) + 540) %% 360 - 180
    // Without a player it is only aimed while it fires.
    if(!client && abs(beside) > HELD_CONE)
        return 0
    // Right behind the back, the gun does not jump from one side to the other.
    if(abs(beside) > 150 && held_angle)
        beside = held_angle > 0 ? HELD_CONE : -HELD_CONE
    return round(max(-HELD_CONE, min(beside, HELD_CONE)) * share, HELD_STEP)

// How far the picture of the character is moved from its tile, as in ShowOffset().
/mob/player/proc/ShownOffset()
    if(IsFlat())
        return list(0, 0)
    return list(shuffle_x + round(sway_x, 1) + gesture_x + cover_x, shuffle_y + round(sway_y, 1) + gesture_y + cover_y)

// Called by Fire() when the place of the shot is known, so the gun is where the shot begins.
/mob/player/proc/AimHeldGun()
    if((lean_x || lean_y) && !LeansAround())
        held_lean_until = world.time + HELD_LEANS
    ShowHeldGun()

// The end of the barrel as it is seen right now, on the map in pixels.
/mob/player/proc/MuzzlePlace()
    var/size = world.icon_size
    var/list/body = ShownOffset()
    var/list/glide = GlideLeft()
    return list((x - 0.5) * size + muzzle_x + body[1] + glide[1], (y - 0.5) * size + muzzle_y + body[2] + glide[2])
