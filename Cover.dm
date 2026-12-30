// Cover, peeking and suppression. Included by Combat.dm.
//
// Anything solid can be cover: give it a cover_value from 1 to 100.
//   below COVER_SOLID  light: poor sight over it while dug in
//   from COVER_SOLID   solid: no sight over it at all while dug in
//   Half of the value is also the chance in percent that it stops a shot at someone
//   who only peeks over it or stands behind it.
// C snaps to the cover in the direction of the mouse, and leaves it again. The keys
// for walking move along it and around its corners.
//
// Dug in, the character sits with the back against the cover, and nothing from its
// side can hit. That side is a quarter of all directions. The right mouse button
// peeks. Shooting without it is blind fire. A wall can only be used at its ends.
// The right mouse button and a key for walking open a door on that side (Serijas).
//
// Shots that pass closely suppress. It fades after a pause. While it is high,
// everything takes longer, and in cover it can pin someone down for a moment.
// Getting into cover also calms Stress for a moment, see StartCoverRest() in Health.dm.

#define SHIMMY_DELAY 5
// Pixels between the middle of the tile and the cover.
#define COVER_SNUG 16
// How far a character leans out beside a wall.
#define CORNER_LEAN 30

// Tenths of a second without shots before suppression fades, and percent per second.
#define SUPPRESSION_REST 15
#define SUPPRESSION_FADE 14
// At full suppression everything takes this much longer.
#define SUPPRESSION_SLOWS 0.75
#define PINNED_FROM 80
#define PINNED_TIME 25
// Nobody can be pinned again before this time is over.
#define PINNED_PAUSE 90

/atom
    var/cover_value = 0

/turf/wall
    cover_value = COVER_WALL

// Drafts. Every other object works, too.
/obj/cover
    name = "Crate"
    desc = "A cargo crate. Low enough to look over it."
    icon = 'Cover.dmi'
    icon_state = "crate"
    density = 1
    cover_value = COVER_LIGHT
    // Things can lie on it, see Pickup.dm.
    surface_height = 16
    // Among the people, so whoever stands behind it is partly hidden.
    plane = PEOPLE_PLANE

/obj/cover/New()
    ..()
    layer = DepthLayer(y) - 0.0002

/obj/cover/barrier
    name = "Barrier"
    desc = "A massive barrier. It stops everything, and nobody looks over it."
    icon_state = "barrier"
    cover_value = 90
    surface_height = 0

// Walls and pillars: nobody peeks over them, only around their corners, and they stop every shot.
/proc/IsWall(atom/thing)
    return thing && thing.cover_value >= COVER_WALL

// What gives cover on a tile, or null.
/proc/CoverOn(turf/tile)
    if(!tile)
        return null
    if(tile.cover_value && tile.density)
        return tile
    for(var/obj/thing in tile)
        if(thing.cover_value && thing.density)
            return thing
    return null

/mob/player
    // Where the cover is, seen from the character, or 0.
    var/tmp/cover_dir = 0
    var/tmp/atom/cover_thing
    var/tmp/is_peeking = 0
    var/tmp/wants_peek = 0
    // The side of a wall the character leans out at, or 0.
    var/tmp/peek_side = 0
    var/tmp/is_cover_moving = 0
    var/tmp/cover_x = 0
    var/tmp/cover_y = 0

/mob/player/proc/IsDugIn()
    return cover_dir && !is_peeking

// Shooting over or around the cover without looking. Away from it there is nothing in
// the way.
/mob/player/proc/IsBlind()
    return IsDugIn() && AngleBetween(aim_angle, DirectionAngle(cover_dir)) < 90

/mob/player/proc/IsPinned()
    return cover_dir && world.time < pinned_until

/mob/player/verb/TakeCover()
    set name = "Take Cover"
    set category = "Combat"
    if(!CanAct() || is_cover_moving)
        return
    if(!cover_dir && IsProne())
        ChatLine("Not while you are lying down.")
    else if(!cover_dir)
        SnapToCover()
    else if(IsPinned())
        ChatLine("You are pinned down.")
    else
        LeaveCover()

// Looks at the tile the character is on and at the four around it. The cover that
// is closest to the direction of the mouse wins, but standing still counts a bit.
/mob/player/proc/SnapToCover()
    UpdateAim()
    var/wanted = client && !isnull(client.mouse_x) ? aim_angle : DirectionAngle(dir)
    var/list/places = list(loc)
    for(var/direction in list(NORTH, SOUTH, EAST, WEST))
        var/turf/tile = get_step(src, direction)
        if(SpawnIsFree(tile))
            places += tile
    var/turf/best_place
    var/best_dir = 0
    var/best_score = 0
    for(var/turf/place in places)
        for(var/direction in list(NORTH, SOUTH, EAST, WEST))
            var/turf/tile = get_step(place, direction)
            if(!CoverOn(tile))
                continue
            var/score = AngleBetween(wanted, AngleTo(tile.x - x, tile.y - y))
            if(place != loc)
                score += 30
            if(!best_dir || score < best_score)
                best_place = place
                best_dir = direction
                best_score = score
    if(!best_dir)
        ChatLine("There is no cover here.")
        return
    if(best_place != loc)
        next_move_time = 0
        is_cover_moving = 1
        var/arrived = Move(best_place, get_dir(src, best_place))
        is_cover_moving = 0
        if(!arrived)
            return
    DigIn(best_dir)

/mob/player/proc/DigIn(direction)
    // Not for going on along the cover.
    if(!cover_dir)
        StartCoverRest()
    cover_dir = direction
    cover_thing = CoverOn(get_step(src, direction))
    is_peeking = 0
    wants_peek = 0
    peek_side = 0
    ResetShuffle()
    CoverChanged()

/mob/player/proc/LeaveCover()
    if(!cover_dir)
        return
    cover_dir = 0
    cover_rest_until = 0
    cover_thing = null
    is_peeking = 0
    wants_peek = 0
    peek_side = 0
    CoverChanged()

// Position and sight follow from what the character does now.
/mob/player/proc/CoverChanged()
    cover_x = 0
    cover_y = 0
    if(cover_dir)
        // Someone who peeks over low cover comes up from it a little.
        var/snug = is_peeking && !peek_side ? COVER_SNUG / 2 : COVER_SNUG
        cover_x = cover_dir == EAST ? snug : cover_dir == WEST ? -snug : 0
        cover_y = cover_dir == NORTH ? snug : cover_dir == SOUTH ? -snug / 2 : 0
        switch(peek_side)
            if(EAST)
                cover_x += CORNER_LEAN
            if(WEST)
                cover_x -= CORNER_LEAN
            if(NORTH)
                cover_y += CORNER_LEAN
            if(SOUTH)
                cover_y -= CORNER_LEAN
    ShowOffset(2)
    SightChanged()
    if(client)
        client.UpdateCoverVision()
        client.UpdatePeekView()

// Called by SightChanged(). Nothing turns a dug-in character away from the cover's
// opposite side, and cover that is gone or left behind does not count any more.
/mob/player/proc/KeepCover()
    if(!cover_dir || is_cover_moving)
        return
    if(!cover_thing || CoverOn(get_step(src, cover_dir)) != cover_thing)
        LeaveCover()
    else if(!is_peeking)
        dir = turn(cover_dir, 180)

// ---- Along the cover and around its corners. Called by Move().

/mob/player/proc/CoverMove(direction)
    if(is_peek_held || is_peeking)
        var/obj/door/door = DoorFromCover(direction)
        if(door)
            OpenFromCover(door)
            // Also once it is open, or a key that is still down would lead out of the cover.
            return 0
    if(is_peeking || world.time < next_move_time)
        return 0
    var/along = direction & ((cover_dir & (NORTH | SOUTH)) ? (EAST | WEST) : (NORTH | SOUTH))
    if(!along)
        return 0
    var/turf/beside = get_step(src, along)
    // An inner corner: the back against the other side, on the same tile.
    if(CoverOn(beside))
        next_move_time = world.time + SHIMMY_DELAY * SlowFactor() * LegFactor()
        DigIn(along)
        return 0
    if(!SpawnIsFree(beside))
        return 0
    var/turf/goal
    var/new_dir = cover_dir
    if(CoverOn(get_step(beside, cover_dir)))
        goal = beside
    else
        // The cover ends here: around its corner, if there is room.
        goal = get_step(beside, cover_dir)
        new_dir = turn(along, 180)
        if(!SpawnIsFree(goal))
            return 0
    is_cover_moving = 1
    . = Move(goal, get_dir(src, goal))
    is_cover_moving = 0
    if(.)
        next_move_time = world.time + SHIMMY_DELAY * SlowFactor() * LegFactor()
        DigIn(new_dir)

// ---- Doors

// Tenths of a second before a key that is held down tries the same door again.
#define COVER_DOOR_PAUSE 15

/mob/player
    // The right mouse button is down, also where there is nothing to peek at.
    var/tmp/is_peek_held = 0
    var/tmp/next_cover_door = 0

// The door in this direction, or null. With the back to the wall beside a door, the door
// is diagonally ahead, so either of the two keys towards it works. Of two doors, the one
// closest to the mouse counts.
/mob/player/proc/DoorFromCover(direction)
    var/obj/door/door = DoorOn(get_step(src, direction))
    if(door || (direction & (direction - 1)))
        return door
    var/least = 0
    for(var/side in list(turn(direction, 90), turn(direction, -90)))
        // Not through the corner between two walls.
        var/turf/ahead = get_step(src, direction)
        var/turf/beside = get_step(src, side)
        if(!ahead || !beside || (ahead.density && beside.density))
            continue
        var/obj/door/other = DoorOn(get_step(src, direction | side))
        if(!other)
            continue
        var/away = AngleBetween(aim_angle, DirectionAngle(side))
        if(!door || away < least)
            door = other
            least = away
    return door

// The same as "Open" in the menu of the door, with the same answers if it stays shut.
/mob/player/proc/OpenFromCover(obj/door/door)
    if(!CanAct() || world.time < next_cover_door || door.is_open || door.is_sliding || door.is_waking)
        return
    next_cover_door = world.time + COVER_DOOR_PAUSE
    door.DoContextAction("Open", src)

/proc/IsDoorShut(turf/tile)
    var/obj/door/door = DoorOn(tile)
    return door && door.density

// Called by SetSolid() in Doors.dm. A door that shuts ends the look past it, and one that
// opens gives it to whoever still holds the button.
/mob/player/proc/CoverDoorChanged()
    if(!cover_dir || !IsWall(cover_thing))
        return
    if(!is_peeking)
        if(is_peek_held && !wants_peek && CornerSide())
            spawn(0)
                StartPeeking()
        return
    if(!IsDoorShut(get_step(src, peek_side)) && !IsDoorShut(get_step(src, peek_side | cover_dir)))
        return
    var/side = CornerSide()
    if(side)
        peek_side = side
        CoverChanged()
    else
        StopPeeking()

/mob/player/proc/IsBesideDoor()
    for(var/direction in list(NORTH, SOUTH, EAST, WEST))
        if(DoorFromCover(direction))
            return 1
    return 0

// ---- Peeking

// At which side of the wall behind the back there is a view past it, or 0. If both
// are open, the mouse decides.
/mob/player/proc/CornerSide()
    var/best = 0
    var/best_score = 0
    for(var/side in list(turn(cover_dir, 90), turn(cover_dir, -90)))
        var/turf/beside = get_step(src, side)
        var/turf/beyond = get_step(beside, cover_dir)
        if(!beside || !beyond || IsBlocking(beside) || IsBlocking(beyond))
            continue
        if(IsDoorShut(beside) || IsDoorShut(beyond))
            continue
        var/score = AngleBetween(aim_angle, DirectionAngle(side))
        if(!best || score < best_score)
            best = side
            best_score = score
    return best

/mob/player/proc/StartPeeking()
    if(!cover_dir || is_peeking || !CanAct())
        return
    if(IsPinned())
        ChatLine("You are pinned down.")
        return
    var/side = IsWall(cover_thing) ? CornerSide() : 0
    if(IsWall(cover_thing) && !side)
        // Beside a door, the button may be meant for that.
        if(!IsBesideDoor())
            ChatLine("There is no corner here to look around.")
        return
    wants_peek = 1
    // Suppressed, it takes some courage first.
    var/wait = round((SlowFactor() - 1) * 6)
    if(wait)
        sleep(wait)
        if(!wants_peek || !cover_dir || is_peeking || IsPinned() || !CanAct())
            wants_peek = is_peeking
            return
    is_peeking = 1
    cover_rest_until = 0
    peek_side = side
    UpdateAim()
    FaceAngle(aim_angle)
    CoverChanged()

// While peeking at a wall that is open at both ends, the mouse changes the side. Only
// when it is clearly on the other one.
/mob/player/proc/KeepCornerSide()
    if(!is_peeking || !peek_side)
        return
    var/side = CornerSide()
    if(!side || side == peek_side)
        return
    if(AngleBetween(aim_angle, DirectionAngle(side)) + 20 > AngleBetween(aim_angle, DirectionAngle(peek_side)))
        return
    peek_side = side
    CoverChanged()

/mob/player/proc/StopPeeking()
    wants_peek = 0
    if(!is_peeking)
        return
    is_peeking = 0
    StartCoverRest()
    peek_side = 0
    CoverChanged()

// ---- Protection and sight

// Nothing from this place can hit, because the cover is in between.
/mob/player/proc/CoversAgainst(from_x, from_y)
    if(!IsDugIn())
        return 0
    var/size = world.icon_size
    return AngleBetween(AngleTo(from_x - (x - 0.5) * size, from_y - (y - 0.5) * size), DirectionAngle(cover_dir)) <= 45

// Called by SightLevel() while dug in.
/mob/player/proc/CoverSight(turf/here, turf/there)
    var/over = 0
    switch(cover_dir)
        if(NORTH)
            over = there.y - here.y
        if(SOUTH)
            over = here.y - there.y
        if(EAST)
            over = there.x - here.x
        if(WEST)
            over = here.x - there.x
    if(over <= 0)
        return SIGHT_FULL
    return cover_thing && cover_thing.cover_value < COVER_SOLID ? SIGHT_SENSED : SIGHT_NONE

// ---- Suppression, from 0 to 100

/mob/player
    var/tmp/suppression = 0
    var/tmp/suppressed_until = 0
    var/tmp/pinned_until = 0
    var/tmp/next_pinned = 0

/mob/player/proc/AddSuppression(amount)
    if(IsDown() || is_ghosting)
        return
    suppression = min(100, suppression + amount)
    suppressed_until = world.time + SUPPRESSION_REST
    if(cover_dir && suppression >= PINNED_FROM && world.time >= next_pinned)
        pinned_until = world.time + PINNED_TIME
        next_pinned = world.time + PINNED_PAUSE
        StopPeeking()

/mob/player/proc/CalmDown()
    if(suppression > 0 && world.time >= suppressed_until)
        suppression = max(0, suppression - SUPPRESSION_FADE * COMBAT_TICK / 10)

// 1 is normal. Everything that takes time is multiplied by this.
/mob/player/proc/SlowFactor()
    return 1 + suppression / 100 * SUPPRESSION_SLOWS
