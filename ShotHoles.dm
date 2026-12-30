// Holes that shots leave behind. Included by Combat.dm.
//
// Shots are hot plasma (Serijas): they never bounce off, they burn a hole into whatever
// stops them, also into the floor when someone aims at it. It glows, cools down within HOLE_COOLS and stays as a dark scorch mark until
// the round ends. Bodies have wounds instead, see Health.dm.
//
// Every wall, crate or door keeps its own holes together in `shot_holes`, the oldest first,
// so cleaning or repairing it later only has to delete what is in that list.
// The pictures are in CombatEffects.dmi, drawn by Tools\draw_combat.py: "hole1" to "hole3",
// "pellet1" to "pellet3" for shotguns, the same with "floor_" in front for the floor, and
// each again as "_hot" for the glow.

// Tenths of a second until a hole is cold.
#define HOLE_COOLS 30
// The oldest ones disappear first, on one wall or thing, and in the whole world.
#define HOLES_EACH 24
#define HOLES_TOTAL 400
// Pixels between the middle of a hole and the edge of what it is in.
#define HOLE_MARGIN 6

var/global/list/all_shot_holes = list()

/atom
    var/tmp/list/shot_holes

// ---- Where holes fit

// The part of the picture that can have holes, in pixels from the lower left corner of the
// tile: list(left, bottom, right, top). Null if shots just disappear in it.
/atom/proc/HoleArea()
    return list(0, 0, 63, 63)

// Where they are drawn, for whatever has more than one layer.
/atom/proc/HoleLayer()
    return layer + 0.00003

// There is nothing to burn.
/turf/wall/void/HoleArea()
    return null

/obj/cover/HoleArea()
    return list(2, 2, 61, 49)

/obj/cover/barrier/HoleArea()
    return list(2, 2, 61, 85)

/obj/door/HoleArea()
    return is_sideways ? list(17, 0, 46, 127) : list(0, 0, 63, 126)

/obj/effect/door_part/HoleArea()
    return main ? main.HoleArea() : null

// While a door moves or stands open, its holes are hidden, see SetBodies() in Doors.dm.
/atom/proc/ShowsHoles()
    return 1

/obj/door/ShowsHoles()
    return !is_open && !is_sliding

/obj/effect/door_part/ShowsHoles()
    return main && main.ShowsHoles()

// What is drawn at this place of the map, in pixels: something solid, a wall or the floor.
// People don't count.
/proc/ThingDrawnAt(place_x, place_y, map_z)
    var/size = world.icon_size
    var/turf/tile = locate(round(place_x / size) + 1, round(place_y / size) + 1, map_z)
    if(!tile)
        return null
    // Doors and barriers reach over the tile behind them, so what stands in front comes first.
    for(var/turf/place in list(get_step(tile, SOUTH), tile))
        for(var/obj/thing in place)
            if(!thing.density)
                continue
            var/list/area = thing.HoleArea()
            if(!area)
                continue
            var/across = place_x - (place.x - 1) * size
            var/up = place_y - (place.y - 1) * size
            if(across >= area[1] && across <= area[3] && up >= area[2] && up <= area[4])
                return thing
    return tile

// Where a shot lands that was aimed at a place, see Scatter() in Weapons.dm: list(thing, x, y)
// in pixels on the map. Null if something else stopped it on the way, or nothing there can
// have a hole.
/proc/LandingSpot(list/land, atom/struck, mob/player/shooter)
    var/size = world.icon_size
    var/place_x = land[1]
    var/place_y = land[2]
    var/atom/aimed = land[3]
    var/turf/tile = locate(round(place_x / size) + 1, round(place_y / size) + 1, shooter.z)
    if(!tile)
        return null
    if(!struck)
        // Only shots at the floor end without hitting anything.
        if(!isturf(aimed) || aimed.density || !tile.HoleArea())
            return null
        if(!tile.density)
            return list(tile, round(place_x, 1), round(place_y, 1))
        // Just over the edge of a wall.
        struck = tile
    var/atom/thing = struck
    if(isturf(struck) && tile != struck && tile.density && get_dist(tile, struck) <= 3 && (tile in view(shooter.LooksFrom())))
        // Another piece of the same wall, for example along it.
        thing = tile
    var/list/area = thing.HoleArea()
    if(!area)
        return null
    var/turf/corner = TurfOf(thing)
    var/left = (corner.x - 1) * size + area[1] + EdgeMargin(thing, WEST)
    var/right = (corner.x - 1) * size + area[3] - EdgeMargin(thing, EAST)
    var/bottom = (corner.y - 1) * size + area[2] + EdgeMargin(thing, SOUTH)
    var/top = (corner.y - 1) * size + area[4] - EdgeMargin(thing, NORTH)
    var/new_x = max(left, min(right, place_x))
    var/new_y = max(bottom, min(top, place_y))
    // Too far away: it was stopped before it got there.
    if(abs(new_x - place_x) > size / 2 || abs(new_y - place_y) > size / 2)
        return null
    return list(thing, round(new_x, 1), round(new_y, 1))

// How far a hole stays away from this side. Walls go on in the next piece.
/proc/EdgeMargin(atom/thing, side)
    var/turf/next = isturf(thing) ? get_step(thing, side) : null
    return istype(next, /turf/wall) && next.HoleArea() ? 0 : HOLE_MARGIN

// Where a shot that ends at this place of the map shows on what it hit: list(thing, x, y) in
// pixels on the map, or null. The place is on the floor, and the height is from ShotHeight().
// Shots fly above the floor, so without this a hole could float above a low crate, or on the
// floor behind a wall.
/proc/HoleSpot(atom/thing, turf/before, place_x, place_y, height)
    var/size = world.icon_size
    var/is_from_side = before && before.x != thing.x
    if(is_from_side && isturf(thing))
        // From the side, a high shot shows on the next piece of the same wall, if that is open
        // to this side, too.
        var/turf/above = locate(thing.x, round((place_y + height) / size) + 1, thing.z)
        var/turf/beside = above ? locate(before.x, above.y, thing.z) : null
        if(istype(above, /turf/wall) && above.HoleArea() && beside && !beside.density && !beside.opacity)
            thing = above
    var/list/area = thing.HoleArea()
    if(!area)
        return null
    var/turf/tile = TurfOf(thing)
    var/corner_x = (tile.x - 1) * size
    var/corner_y = (tile.y - 1) * size
    var/bottom = corner_y + area[2] + HOLE_MARGIN
    var/top = corner_y + area[4] - HOLE_MARGIN
    place_y += height
    if(!is_from_side || place_y > top)
        // Walls and cover are drawn lower than people. A shot at the head still lands high on
        // them and one at the legs low, a little scattered, so they are not all in one row.
        place_y = bottom + (top - bottom) * (height + size / 2) / BODY_HEIGHT + rand(-4, 4)
    var/left = corner_x + area[1] + HOLE_MARGIN
    var/right = corner_x + area[3] - HOLE_MARGIN
    place_x = max(left, min(right, place_x))
    if(is_from_side)
        // Scattered along this side, too.
        place_x = max(left, min(right, place_x + (thing.x - before.x) * rand(0, 10)))
    return list(thing, round(place_x, 1), round(max(bottom, min(top, place_y)), 1))

// ---- The holes

/obj/effect/shot_hole
    name = "shot hole"
    icon = 'CombatEffects.dmi'
    density = 0
    mouse_opacity = 0
    var/tmp/atom/thing
    var/tmp/obj/effect/hole_glow/glow

/obj/effect/hole_glow
    name = "glow"
    icon = 'CombatEffects.dmi'
    density = 0
    mouse_opacity = 0

/obj/effect/shot_hole/Del()
    all_shot_holes -= src
    if(thing)
        thing:vis_contents -= src
        // A tile that was exchanged for another one has lost its list.
        if(thing.shot_holes)
            thing.shot_holes -= src
    if(glow)
        del(glow)
    ..()

// The place is in pixels on the map, from LandingSpot() or HoleSpot().
/proc/BurnHole(atom/thing, place_x, place_y, is_pellet = 0)
    var/turf/tile = TurfOf(thing)
    if(!thing.shot_holes)
        thing.shot_holes = list()
    else if(thing.shot_holes.len >= HOLES_EACH)
        // Not del(list[1]), which empties the entry before Del() can take it out.
        var/obj/effect/shot_hole/oldest = thing.shot_holes[1]
        del(oldest)
    if(all_shot_holes.len >= HOLES_TOTAL)
        var/obj/effect/shot_hole/oldest_of_all = all_shot_holes[1]
        del(oldest_of_all)
    var/obj/effect/shot_hole/hole = new
    hole.thing = thing
    hole.icon_state = "[thing == tile && !tile.density ? "floor_" : ""][is_pellet ? "pellet" : "hole"][rand(1, 3)]"
    // Right above the thing, but still below the light of a door and people in front of it.
    hole.plane = thing.plane
    hole.layer = thing.HoleLayer()
    hole.pixel_x = place_x - (tile.x - 0.5) * world.icon_size
    hole.pixel_y = place_y - (tile.y - 0.5) * world.icon_size
    // Sometimes the other way round, for more variety. Their light always comes from above.
    hole.transform = matrix(pick(-1, 1), 0, 0, 0, 1, 0)
    if(!thing.ShowsHoles())
        hole.alpha = 0
    hole.Heat()
    thing:vis_contents += hole
    thing.shot_holes += hole
    all_shot_holes += hole
    PlaceShot(tile.z, place_x, place_y, "impact", 4)
    var/obj/effect/shot/smoke = PlaceShot(tile.z, place_x, place_y, "smoke", 14)
    if(smoke)
        smoke.alpha = is_pellet ? 90 : 170
        animate(smoke, alpha = 0, pixel_y = smoke.pixel_y + 16, time = 14)
    return hole

// Yellow, orange, dark red, and gone.
/obj/effect/shot_hole/proc/Heat()
    glow = new
    glow.icon_state = "[icon_state]_hot"
    glow.plane = plane
    glow.layer = layer + 0.00003
    vis_contents += glow
    animate(glow, color = "#FFA060", time = HOLE_COOLS / 3)
    animate(color = "#C04020", alpha = 190, time = HOLE_COOLS / 3)
    animate(alpha = 0, time = HOLE_COOLS / 3)
    spawn(HOLE_COOLS + 1)
        if(glow)
            del(glow)
