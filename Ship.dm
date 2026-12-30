// The ship set: floors, walls, seats, holo monitors, furniture and lights for the map.
// Included by Turfs.dm. Tools\draw_ship.py draws the pictures.
//
// Place everything in the map editor. The names go from the group to the single piece, for example
// /obj/ship/seat/council is the group and /obj/ship/seat/council/south the seat that faces south.
// Place the pieces, not the groups. What joins its neighbors does so when the game starts, so the
// editor shows each piece as if it stood alone.
//
// WALLS   /turf/wall/ship. Each one is a single tile of 64 x 64, and all fit to each other.
//         /pillar (from the front), /pillar_left and /pillar_right, each with
//             /one     joins every pillar above and below it, of all three kinds
//             /upper   the same, but always ends at the top
//             /lower   the same, but always ends at the bottom
//         /ceiling     walls from above, a single piece that fits itself to all sides
//         /window/long joins to the left and right, /window/upright up and down
//         /plain/plates and /plain/vents join nothing
//         /obj/ship/trim/top and /trim/base are an upper edge and a base board to lay on top.
//         Players see through windows, but nobody walks or shoots through them.
// PILLARS WITHOUT A WALL are objects, so they go on top of any floor. Each has /one, /upper and
//         /lower like the pillars above. Nobody walks or shoots through them.
//         /obj/ship/pillar stands alone.
//         /obj/ship/wallcap closes the end of a wall: /left and /front_left the left end,
//         /right and /front_right the right end. Without a pillar there are
//         /plain, /window_long and /window_upright, each with /left and /right.
//         An upper edge, a base board or a wall light on a wallcap ends with the wall.
// FLOORS  /turf/floor/ship: /tiled, /wide, /long, /small, /grate/wide, /grate/long and /slate
// SEATS   /obj/ship/seat: council, pilot, mess, sofa. Nobody is stopped by them. Sofas make their
//         corners and the middle of a star by themselves.
// HOLO    /obj/ship/holo/console and /obj/ship/holo/stand
// LIGHTS  /obj/ship/light/strip and /dots lie on the floor along the edge they are named after,
//         with /corner and /curve around a corner. /obj/ship/light/wall is placed on a
//         wall. light_color can be changed for each one in the editor.
//
// ShipOldNames.dm holds the names from before 30 December 2026, for maps that still use them.

// ==== Floors

/turf/floor/ship
    name = "Deck plate"
    desc = "A heavy plate, bolted into its frame."
    icon = 'ShipFloors.dmi'
    icon_state = "tiled"

/turf/floor/ship/tiled

/turf/floor/ship/wide
    icon_state = "tiled_wide"

/turf/floor/ship/long
    icon_state = "tiled_long"

/turf/floor/ship/small
    name = "Deck tiles"
    desc = "Small tiles, easy to clean."
    icon_state = "tiled_small"

/turf/floor/ship/grate
    name = "Deck grate"
    desc = "Ribbed metal. Something hums below it."
    icon_state = "grate_long"

/turf/floor/ship/grate/long

/turf/floor/ship/grate/wide
    icon_state = "grate_wide"

/turf/floor/ship/slate
    name = "Slate floor"
    desc = "Smooth, dark slate."
    icon_state = "slate0"

// One large picture of 4 x 4 tiles, so there are no seams.
/turf/floor/ship/slate/New()
    ..()
    icon_state = "slate[x % 4 + (3 - y % 4) * 4]"

// ==== Walls

/turf/wall/ship
    name = "Bulkhead"
    desc = "Dark, plain plates."
    icon = 'ShipWalls.dmi'
    icon_state = "plain"
    // What the names of its pictures begin with.
    var/look = ""
    // The same for the picture of only the pillar, in ShipPillars.dmi.
    var/over = ""
    var/tmp/image/over_image

// Lights and their glow never go over a pillar (Serijas), so it is drawn once more above them.
// These are the steps from a wall to what lies on it: lights are 2, pillars 3, edges 4, holes 5.
#define PILLAR_STEP 3
#define HOLE_STEP 5
#define HighStep(number) ((number) * 0.00001)
#define LowStep(number) (2.5 + (number) * 0.05)

/proc/PillarOver(atom/thing, look, over)
    if(!over)
        return null
    . = image('ShipPillars.dmi', "[over][copytext(thing.icon_state, length(look) + 1)]")

// Chooses the picture that fits to the neighbors.
/turf/wall/ship/proc/Join()
    return

/turf/wall/ship/New()
    ..()
    // After the doors and lights have found their places.
    spawn(3)
        Join()
        // While the map starts, all others do it themselves.
        if(world.time <= 10)
            spawn(0)
                if(!istype(get_step(src, SOUTH), /turf/wall/ship))
                    ShowColumn()

// Something was built or taken away during the game: the walls around it fit themselves again.
/turf/New()
    ..()
    if(world.time > 10)
        spawn(4)
            for(var/turf/wall/ship/wall in range(1, src))
                wall.Join()
            for(var/turf/wall/ship/wall in range(1, src))
                wall.ShowColumn()
            for(var/obj/ship/pillar/pillar in range(1, src))
                pillar.Join()

// ---- Pillars. All of them join each other up and down. The two letters at the end of a picture
// are its upper and its lower end: "c" is closed, "s" goes on in the same kind and "j" in another.

/turf/wall/ship/pillar
    desc = "Angled pillars carry the hull."
    icon_state = "pillar_front_cc"
    look = "pillar_front"
    over = "solo"
    // NORTH or SOUTH: nothing goes on there, whatever is beside it.
    var/closed_side = 0

/turf/wall/ship/pillar/Join()
    icon_state = "[look]_[End(NORTH, SOUTH)][End(SOUTH, NORTH)]"
    if(over_image)
        overlays -= over_image
    over_image = PillarOver(src, look, over)
    over_image.plane = GROUND_PLANE
    over_image.layer = LowStep(PILLAR_STEP)
    overlays += over_image

/turf/wall/ship/pillar/proc/End(side, opposite)
    var/turf/wall/ship/pillar/other = get_step(src, side)
    if(closed_side == side || !istype(other) || other.closed_side == opposite)
        return "c"
    return other.look == look ? "s" : "j"

/turf/wall/ship/pillar/one
/turf/wall/ship/pillar/upper
    icon_state = "pillar_front_cs"
    closed_side = NORTH
/turf/wall/ship/pillar/lower
    icon_state = "pillar_front_sc"
    closed_side = SOUTH

/turf/wall/ship/pillar_left
    parent_type = /turf/wall/ship/pillar
    icon_state = "pillar_left_cc"
    look = "pillar_left"
    over = "over_left"
/turf/wall/ship/pillar_left/one
/turf/wall/ship/pillar_left/upper
    icon_state = "pillar_left_cs"
    closed_side = NORTH
/turf/wall/ship/pillar_left/lower
    icon_state = "pillar_left_sc"
    closed_side = SOUTH

/turf/wall/ship/pillar_right
    parent_type = /turf/wall/ship/pillar
    icon_state = "pillar_right_cc"
    look = "pillar_right"
    over = "over_right"
/turf/wall/ship/pillar_right/one
/turf/wall/ship/pillar_right/upper
    icon_state = "pillar_right_cs"
    closed_side = NORTH
/turf/wall/ship/pillar_right/lower
    icon_state = "pillar_right_sc"
    closed_side = SOUTH

// ---- No pillars and no windows

/turf/wall/ship/plain
/turf/wall/ship/plain/plates
/turf/wall/ship/plain/vents
    desc = "A locker behind a plate, and vents below it."
    icon_state = "vents"

// ---- The ceiling: walls from above. A picture is named after the sides where nothing goes on.
// Where two ceilings meet around a corner of the room, that corner is laid on top.

/turf/wall/ship/ceiling
    name = "Ceiling"
    desc = "The hull is thick here."
    icon_state = "ceiling_north_south_east_west"
    look = "ceiling"
    var/tmp/list/corners

/turf/wall/ship/ceiling/proc/GoesOn(side)
    return istype(get_step(src, side), /turf/wall/ship/ceiling)

/turf/wall/ship/ceiling/Join()
    var/edges = ""
    if(!GoesOn(NORTH))
        edges += "_north"
    if(!GoesOn(SOUTH))
        edges += "_south"
    if(!GoesOn(EAST))
        edges += "_east"
    if(!GoesOn(WEST))
        edges += "_west"
    icon_state = "ceiling[edges || "_center"]"
    if(corners)
        overlays -= corners
    corners = list()
    for(var/side in list(NORTH, SOUTH))
        for(var/other in list(EAST, WEST))
            if(GoesOn(side) && GoesOn(other) && !GoesOn(side | other))
                corners += "ceiling_corner_[side == NORTH ? "north" : "south"]_[other == EAST ? "east" : "west"]"
    overlays += corners

// ---- Windows join only their own kind. The number of the picture adds up which ends are closed,
// 1 the first and 2 the last, so 3 is a whole one on a single tile.

/turf/wall/ship/window
    name = "Window"
    desc = "A long, slim window of armored glass."
    icon_state = "window3"
    opacity = 0
    look = "window"
    var/first_side = WEST
    var/last_side = EAST

/turf/wall/ship/window/long

/turf/wall/ship/window/upright
    desc = "Tall, slim windows of armored glass."
    icon_state = "upright3"
    look = "upright"
    first_side = NORTH
    last_side = SOUTH

/turf/wall/ship/window/Join()
    icon_state = "[look][(GoesOn(first_side) ? 0 : 1) + (GoesOn(last_side) ? 0 : 2)]"

/turf/wall/ship/window/proc/GoesOn(side)
    for(var/obj/ship/wallcap/window_long/cap in get_step(src, side))
        if(look == "window" && cap.open_side == side)
            return 1
    var/turf/wall/ship/window/other = get_step(src, side)
    return istype(other) && other.look == look

// ---- High walls
// BYOND keeps everything behind a wall black, also the walls on top of it. So the lowest wall of
// a column, the one that players stand in front of, shows those above it once more, each one
// at its own place. This changes nothing about how they look.
/turf/wall/ship
    var/tmp/list/shown_above
    // How many walls stand on top of this one.
    var/tmp/walls_above = 0

/turf/wall/ship/proc/ShowColumn()
    var/turf/wall/ship/lowest = src
    while(istype(get_step(lowest, SOUTH), /turf/wall/ship))
        lowest = get_step(lowest, SOUTH)
    lowest.ShowAbove()

/turf/wall/ship/proc/ShowAbove()
    if(shown_above)
        overlays -= shown_above
    shown_above = list()
    walls_above = 0
    var/turf/wall/ship/next = get_step(src, NORTH)
    while(istype(next))
        walls_above++
        // It was the lowest one until now.
        if(next.shown_above)
            next.overlays -= next.shown_above
            next.shown_above = null
        shown_above += Raised(next, walls_above, 0)
        for(var/obj/ship/thing in next)
            shown_above += Raised(thing, walls_above, HighStep(thing.wall_layer))
        if(next.over)
            shown_above += RaisedPillar(next, walls_above)
        next = get_step(next, NORTH)
    // Among the people like a door, so shot holes can lie on the upper part. Not above a door that
    // is seen from the side, because its upper half stands in front of this wall.
    var/obj/door/door = DoorOn(get_step(src, SOUTH))
    var/is_among_people = walls_above && !(door && door.is_sideways)
    plane = is_among_people ? PEOPLE_PLANE : GROUND_PLANE
    layer = is_among_people ? DepthLayer(y) - 0.0006 : TURF_LAYER
    if(over && is_among_people)
        shown_above += RaisedPillar(src, 0)
    overlays += shown_above
    for(var/obj/ship/thing in src)
        if(thing.wall_layer)
            thing.plane = plane
            thing.layer = is_among_people ? layer + HighStep(thing.wall_layer) : LowStep(thing.wall_layer)

/turf/wall/ship/proc/RaisedPillar(turf/wall/ship/wall, tiles)
    var/image/pillar = PillarOver(wall, wall.look, wall.over)
    pillar.pixel_y = tiles * world.icon_size
    pillar.plane = PEOPLE_PLANE
    pillar.layer = DepthLayer(y) - 0.0006 + HighStep(PILLAR_STEP)
    return pillar

/turf/wall/ship/proc/Raised(atom/thing, tiles, extra)
    var/mutable_appearance/copy = new(thing)
    copy.pixel_y = tiles * world.icon_size
    copy.plane = PEOPLE_PLANE
    copy.layer = DepthLayer(y) - 0.0006 + extra
    return copy

/turf/wall/ship/HoleArea()
    return list(0, 0, 63, plane == PEOPLE_PLANE ? 127 : 63)

/turf/wall/ship/HoleLayer()
    return plane == PEOPLE_PLANE ? layer + HighStep(HOLE_STEP) : LowStep(HOLE_STEP)
// ==== Things. Each one shows itself again after it was loaded in a Universe.

/obj/ship
    // The name of its picture.
    var/look = ""
    // For things that hang on a wall, the steps at PILLAR_STEP. 0 for all others.
    var/tmp/wall_layer = 0

/obj/ship/New()
    ..()
    Show()

/obj/ship/Restored()
    ..()
    Show()

/obj/ship/proc/Show()
    return

// Light on the floor or a wall around it. The picture is larger than the tile.
/obj/ship/proc/AddGlow(state, glow_color, glow_plane, glow_layer)
    var/image/glow = image('ShipGlow.dmi', state)
    glow.dir = dir
    glow.pixel_x = -32
    glow.pixel_y = -32
    glow.color = glow_color
    glow.plane = glow_plane
    glow.layer = glow_layer
    glow.mouse_opacity = 0
    overlays += glow

// ---- Seats, made for characters of 64 x 128. "_front" is drawn once more over whoever is on it.

/obj/ship/seat
    icon = 'ShipSeats.dmi'
    plane = PEOPLE_PLANE

/obj/ship/seat/Show()
    overlays.Cut()
    layer = DepthLayer(y) - 0.0003
    AddFront()

/obj/ship/seat/proc/AddFront()
    var/image/front = image(icon, "[look]_front")
    front.dir = dir
    front.plane = PEOPLE_PLANE
    front.layer = DepthLayer(y) + 0.0003
    overlays += front

/obj/ship/seat/council
    name = "Council seat"
    desc = "A high shell on a swivel foot, padded with dark leather."
    icon_state = "council"
    look = "council"
/obj/ship/seat/council/south
    dir = SOUTH
/obj/ship/seat/council/north
    dir = NORTH
/obj/ship/seat/council/east
    dir = EAST
/obj/ship/seat/council/west
    dir = WEST

// All of it is drawn over whoever is on it, except facing south, then it is behind them (Serijas).
/obj/ship/seat/pilot
    name = "Pilot seat"
    desc = "Slim and hard. The headrest has seen a few rough landings."
    icon_state = "pilot"
    look = "pilot"
/obj/ship/seat/pilot/south
    dir = SOUTH
/obj/ship/seat/pilot/north
    dir = NORTH
/obj/ship/seat/pilot/east
    dir = EAST
/obj/ship/seat/pilot/west
    dir = WEST

/obj/ship/seat/mess
    name = "Mess chair"
    desc = "A round, white chair."
    icon_state = "mess"
    look = "mess"
/obj/ship/seat/mess/south
    dir = SOUTH
/obj/ship/seat/mess/north
    dir = NORTH
/obj/ship/seat/mess/east
    dir = EAST
/obj/ship/seat/mess/west
    dir = WEST

// The side it is named after is where someone on it looks. Put any number beside each other. A
// sofa that looks at the side of another one becomes the corner between them, and one that has the
// backs of four others around it becomes their middle.
/obj/ship/seat/sofa
    name = "Sofa"
    desc = "Soft, padded rolls. Someone wanted this ship to feel like a home."
    icon_state = "sofa"
    look = "sofa"
/obj/ship/seat/sofa/south
    dir = SOUTH
/obj/ship/seat/sofa/north
    dir = NORTH
/obj/ship/seat/sofa/east
    dir = EAST
/obj/ship/seat/sofa/west
    dir = WEST

/obj/ship/seat/sofa
    // What it was placed as. `dir` is what it shows.
    var/tmp/way

/obj/ship/seat/sofa/New()
    way = dir
    ..()
    if(world.time > 10)
        TellNeighbors(loc)

/obj/ship/seat/sofa/Del()
    var/turf/place = loc
    loc = null
    if(isturf(place))
        TellNeighbors(place)
    ..()

/obj/ship/seat/sofa/proc/TellNeighbors(turf/place)
    for(var/obj/ship/seat/sofa/other in orange(1, place))
        other.Join()

/obj/ship/seat/sofa/Show()
    // The neighbors on the map may not exist yet.
    spawn(0)
        Join()

// The sofa beside it on this side, if it looks into one of these directions.
/obj/ship/seat/sofa/proc/Beside(side, ways)
    for(var/obj/ship/seat/sofa/other in get_step(src, side))
        if(other.way & ways)
            return other

/obj/ship/seat/sofa/proc/Join()
    dir = way
    overlays.Cut()
    layer = DepthLayer(y) - 0.0003
    if(Beside(NORTH, NORTH) && Beside(SOUTH, SOUTH) && Beside(EAST, EAST) && Beside(WEST, WEST))
        icon_state = "sofa_middle"
        // Up to the backs on both sides.
        for(var/shift in list(-3, 3))
            var/image/side = image(icon, "sofa_middle")
            side.pixel_x = shift
            side.layer = layer - 0.00001
            side.plane = PEOPLE_PLANE
            overlays += side
        return
    icon_state = "sofa"
    if(way & way - 1)
        // A corner from an older map.
        AddFront()
        return
    var/is_flat = way == NORTH || way == SOUTH
    var/obj/ship/seat/sofa/corner_with = Beside(way, is_flat ? EAST | WEST : NORTH | SOUTH)
    // In the middle of a row it stays straight.
    if(corner_with && !(Beside(is_flat ? EAST : NORTH, way) && Beside(is_flat ? WEST : SOUTH, way)))
        dir = way | (corner_with.way & (is_flat ? EAST | WEST : NORTH | SOUTH))
    AddFront()
// ---- Holo monitors. The side they are named after is where the one who uses them stands.

/obj/ship/holo
    icon = 'ShipHolo.dmi'
    density = 1
    plane = PEOPLE_PLANE

/obj/ship/holo/Show()
    overlays.Cut()
    layer = DepthLayer(y) - 0.0002
    var/image/light = image(icon, "[look]_light")
    light.dir = dir
    light.plane = PEOPLE_PLANE
    light.layer = layer + 0.00001
    overlays += light
    AddGlow("holo", "#FF9A3C", GROUND_PLANE, 2.5)

/obj/ship/holo/console
    name = "Console"
    desc = "Orange light, rows of keys, and a screen made of nothing."
    icon_state = "console"
    look = "console"
    cover_value = 60
/obj/ship/holo/console/south
    dir = SOUTH
/obj/ship/holo/console/north
    dir = NORTH
/obj/ship/holo/console/east
    dir = EAST
/obj/ship/holo/console/west
    dir = WEST

/obj/ship/holo/console/HoleArea()
    return list(2, 9, 61, dir == NORTH ? 56 : 46)

/obj/ship/holo/stand
    name = "Holo monitor"
    desc = "A screen of orange light above a slim foot."
    icon_state = "stand"
    look = "stand"
    cover_value = 20
/obj/ship/holo/stand/south
    dir = SOUTH
/obj/ship/holo/stand/north
    dir = NORTH
/obj/ship/holo/stand/east
    dir = EAST
/obj/ship/holo/stand/west
    dir = WEST

/obj/ship/holo/stand/HoleArea()
    return list(24, 12, 40, 50)

// ---- Furniture

/obj/ship/furniture
    icon = 'ShipFurniture.dmi'
    density = 1
    plane = PEOPLE_PLANE

// The groups themselves have no picture, so they must not stop anyone either.
/obj/ship/furniture/New()
    ..()
    if(type == /obj/ship/furniture || type == /obj/ship/furniture/joined)
        density = 0

/obj/ship/furniture/Show()
    layer = DepthLayer(y) - 0.0002

/obj/ship/furniture/bookshelf
    name = "Bookshelf"
    desc = "Real books, made of paper. Somebody paid a lot to bring them up here."
    icon_state = "bookshelf0"
    cover_value = 90

/obj/ship/furniture/bookshelf/Show()
    ..()
    icon_state = "bookshelf[(x + y) % 3]"

/obj/ship/furniture/bookshelf/HoleArea()
    return list(1, 14, 62, 119)

/obj/ship/furniture/side_table
    name = "Side table"
    desc = "Just large enough for a drink and a datapad."
    icon_state = "side_table"
    cover_value = 20
    surface_height = 14

/obj/ship/furniture/side_table/HoleArea()
    return list(16, 34, 48, 54)

// These join their neighbors of the same kind.
/obj/ship/furniture/joined
    // The sides where it goes on, added up: NORTH, SOUTH, EAST, WEST.
    var/tmp/joins = 0

/obj/ship/furniture/joined/New()
    ..()
    if(world.time > 10)
        TellNeighbors(loc)

/obj/ship/furniture/joined/Show()
    ..()
    // The neighbors on the map may not exist yet.
    spawn(0)
        Join()

/obj/ship/furniture/joined/proc/Join()
    joins = 0
    for(var/side in list(NORTH, SOUTH, EAST, WEST))
        for(var/obj/ship/furniture/joined/other in get_step(src, side))
            if(other.look == look)
                joins |= side
    icon_state = "[look]_[joins]"

/obj/ship/furniture/joined/proc/TellNeighbors(turf/place)
    for(var/obj/ship/furniture/joined/other in orange(1, place))
        other.Join()

/obj/ship/furniture/joined/Del()
    var/turf/place = loc
    loc = null
    if(isturf(place))
        TellNeighbors(place)
    ..()

/obj/ship/furniture/joined/HoleArea()
    return list((joins & WEST) ? 0 : 3, (joins & SOUTH) ? 40 : 6, (joins & EAST) ? 63 : 60, (joins & NORTH) ? 103 : 97)

/obj/ship/furniture/joined/table
    name = "Meeting table"
    desc = "Long, dark and polished. Decisions were made here."
    icon_state = "table_0"
    look = "table"
    cover_value = 40
    surface_height = 36

/obj/ship/furniture/joined/mess_table
    name = "Mess table"
    desc = "White, ribbed and clean, at least for now."
    icon_state = "mess_table_0"
    look = "mess_table"
    cover_value = 40
    surface_height = 36

/obj/ship/furniture/joined/counter
    name = "Counter"
    desc = "A metal worktop with drawers."
    icon_state = "counter_0"
    look = "counter"
    cover_value = 60
    surface_height = 36

/obj/ship/furniture/joined/railing
    name = "Railing"
    desc = "Small red lights run along the handrail."
    icon_state = "railing_12"
    look = "railing"
    cover_value = 10

/obj/ship/furniture/joined/railing/HoleArea()
    return list((joins & WEST) ? 0 : 24, 74, (joins & EAST) ? 63 : 39, 84)

// ---- Pillars without a wall behind them. They join each other up and down like those in a wall,
// and the ends of their pictures have the same letters. They count as walls for walking, shots and
// cover, but one can look past them.

/obj/ship/pillar
    name = "Pillar"
    desc = "Angled pillars carry the hull."
    icon = 'ShipPillars.dmi'
    icon_state = "solo_cc"
    look = "solo"
    // The part of it that lies over the lights, see PillarOver().
    var/over = "solo"
    var/tmp/image/over_image
    density = 1
    cover_value = COVER_WALL
    plane = PEOPLE_PLANE
    // NORTH or SOUTH: nothing goes on there, whatever is beside it.
    var/closed_side = 0
    // 0 for wallcaps that are no pillars, so no pillar goes on there.
    var/is_pillar = 1
    // The side without a wall, WEST or EAST, for wallcaps.
    var/open_side = 0

/obj/ship/pillar/New()
    ..()
    if(world.time > 10)
        TellNeighbors(loc)

/obj/ship/pillar/Del()
    var/turf/place = loc
    loc = null
    if(isturf(place))
        TellNeighbors(place)
    ..()

/obj/ship/pillar/proc/TellNeighbors(turf/place)
    for(var/obj/ship/pillar/other in orange(1, place))
        other.Join()
    // The rest of a high column.
    var/turf/tile = place
    while(IsColumn(get_step(tile, NORTH)))
        tile = get_step(tile, NORTH)
        for(var/obj/ship/pillar/other in tile)
            other.ShowThings()

/obj/ship/pillar/Show()
    // The neighbors on the map may not exist yet.
    spawn(0)
        Join()

/obj/ship/pillar/proc/Join()
    icon_state = "[look]_[End(NORTH, SOUTH)][End(SOUTH, NORTH)]"
    ShowThings()

// A wall or a pillar is here, so a column goes on.
/proc/IsColumn(turf/tile)
    return istype(tile, /turf/wall/ship) || (tile && (locate(/obj/ship/pillar) in tile))

// It lies on the same layers as a wall of this height, see ShowAbove(), so light goes over from
// one to the other. What hangs on it is in front of it, but lights are behind its pillar.
/obj/ship/pillar/proc/ShowThings()
    var/turf/lowest = loc
    if(!isturf(lowest))
        return
    while(IsColumn(get_step(lowest, SOUTH)))
        lowest = get_step(lowest, SOUTH)
    var/is_high = lowest != loc || IsColumn(get_step(src, NORTH))
    plane = is_high ? PEOPLE_PLANE : GROUND_PLANE
    layer = is_high ? DepthLayer(lowest.y) - 0.0006 : 2.45
    if(over_image)
        overlays -= over_image
    over_image = PillarOver(src, look, over)
    over_image.plane = plane
    over_image.layer = is_high ? layer + HighStep(PILLAR_STEP) : LowStep(PILLAR_STEP)
    overlays += over_image
    for(var/obj/ship/thing in loc)
        if(thing.wall_layer)
            thing.plane = plane
            thing.layer = is_high ? layer + HighStep(thing.wall_layer) : LowStep(thing.wall_layer)
            if(open_side)
                thing.FitWallcap(src)

/obj/ship/proc/FitWallcap(obj/ship/wallcap/cap)
    return

/obj/ship/pillar/proc/End(side, opposite)
    if(closed_side != side)
        for(var/obj/ship/pillar/other in get_step(src, side))
            if(other.is_pillar && other.closed_side != opposite)
                return other.look == look ? "s" : "j"
    return "c"

/obj/ship/pillar/HoleLayer()
    return plane == PEOPLE_PLANE ? layer + HighStep(HOLE_STEP) : LowStep(HOLE_STEP)

// Only where there is something to burn at every height.
/obj/ship/pillar/HoleArea()
    return list(21, 0, 42, 63)

/obj/ship/pillar/one
/obj/ship/pillar/upper
    icon_state = "solo_cs"
    closed_side = NORTH
/obj/ship/pillar/lower
    icon_state = "solo_sc"
    closed_side = SOUTH

/obj/ship/wallcap
    parent_type = /obj/ship/pillar
    name = "Wallcap"
    desc = "The end of a wall, closed off with a pillar."
    icon_state = "cap_left_cc"
    look = "cap_left"
    over = "over_left"
    open_side = WEST
    // The end of the names of what lies on it.
    var/trim_end = "left"

/obj/ship/wallcap/HoleArea()
    return list(24, 0, 63, 63)

/obj/ship/wallcap/left
/obj/ship/wallcap/left/one
/obj/ship/wallcap/left/upper
    icon_state = "cap_left_cs"
    closed_side = NORTH
/obj/ship/wallcap/left/lower
    icon_state = "cap_left_sc"
    closed_side = SOUTH

/obj/ship/wallcap/right
    icon_state = "cap_right_cc"
    look = "cap_right"
    over = "over_right"
    open_side = EAST
    trim_end = "right"
/obj/ship/wallcap/right/one
/obj/ship/wallcap/right/upper
    icon_state = "cap_right_cs"
    closed_side = NORTH
/obj/ship/wallcap/right/lower
    icon_state = "cap_right_sc"
    closed_side = SOUTH
/obj/ship/wallcap/right/HoleArea()
    return list(0, 0, 39, 63)

/obj/ship/wallcap/front_left
    icon_state = "cap_front_left_cc"
    look = "cap_front_left"
    over = "solo"
    open_side = WEST
    trim_end = "front_left"
/obj/ship/wallcap/front_left/one
/obj/ship/wallcap/front_left/upper
    icon_state = "cap_front_left_cs"
    closed_side = NORTH
/obj/ship/wallcap/front_left/lower
    icon_state = "cap_front_left_sc"
    closed_side = SOUTH
/obj/ship/wallcap/front_left/HoleArea()
    return list(21, 0, 63, 63)

/obj/ship/wallcap/front_right
    icon_state = "cap_front_right_cc"
    look = "cap_front_right"
    over = "solo"
    open_side = EAST
    trim_end = "front_right"
/obj/ship/wallcap/front_right/one
/obj/ship/wallcap/front_right/upper
    icon_state = "cap_front_right_cs"
    closed_side = NORTH
/obj/ship/wallcap/front_right/lower
    icon_state = "cap_front_right_sc"
    closed_side = SOUTH
/obj/ship/wallcap/front_right/HoleArea()
    return list(0, 0, 42, 63)

// Wallcaps without a pillar. The plain one fits beside every wall.
/obj/ship/wallcap/plain
    desc = "The end of a wall, closed off with a slim beam."
    icon_state = "cap_plain_left"
    look = "cap_plain_left"
    over = "over_plain_left"
    is_pillar = 0
/obj/ship/wallcap/plain/left
/obj/ship/wallcap/plain/right
    icon_state = "cap_plain_right"
    look = "cap_plain_right"
    over = "over_plain_right"
    open_side = EAST
    trim_end = "right"
/obj/ship/wallcap/plain/right/HoleArea()
    return list(0, 0, 39, 63)

/obj/ship/wallcap/plain/Join()
    icon_state = look
    ShowThings()

// Goes on in a /turf/wall/ship/window/long beside it. The number is 1 if it ends on this tile.
/obj/ship/wallcap/window_long
    desc = "A window of armored glass at the end of a wall."
    icon_state = "cap_long_left_1"
    look = "cap_long_left"
    over = "over_long_left"
    is_pillar = 0
/obj/ship/wallcap/window_long/left
/obj/ship/wallcap/window_long/right
    icon_state = "cap_long_right_1"
    look = "cap_long_right"
    over = "over_long_right"
    open_side = EAST
    trim_end = "right"
/obj/ship/wallcap/window_long/right/HoleArea()
    return list(0, 0, 39, 63)

/obj/ship/wallcap/window_long/Join()
    var/ends_here = 1
    var/turf/beside = get_step(src, turn(open_side, 180))
    if(istype(beside, /turf/wall/ship/window/long))
        ends_here = 0
    for(var/obj/ship/wallcap/window_long/other in beside)
        if(other.open_side != open_side)
            ends_here = 0
    icon_state = "[look]_[ends_here]"
    ShowThings()

/obj/ship/wallcap/window_long/TellNeighbors(turf/place)
    ..()
    for(var/turf/wall/ship/window/wall in orange(1, place))
        wall.Join()
        wall.ShowColumn()

// Joins its own kind up and down. The number adds up which ends are closed, like for windows.
/obj/ship/wallcap/window_upright
    desc = "A tall, slim window of armored glass at the end of a wall."
    icon_state = "cap_upright_left_3"
    look = "cap_upright_left"
    over = "over_upright_left"
    is_pillar = 0
/obj/ship/wallcap/window_upright/left
/obj/ship/wallcap/window_upright/right
    icon_state = "cap_upright_right_3"
    look = "cap_upright_right"
    over = "over_upright_right"
    open_side = EAST
    trim_end = "right"
/obj/ship/wallcap/window_upright/right/HoleArea()
    return list(0, 0, 39, 63)

/obj/ship/wallcap/window_upright/Join()
    icon_state = "[look]_[(GoesOn(NORTH) ? 0 : 1) + (GoesOn(SOUTH) ? 0 : 2)]"
    ShowThings()

/obj/ship/wallcap/window_upright/proc/GoesOn(side)
    for(var/obj/ship/wallcap/window_upright/other in get_step(src, side))
        if(other.look == look)
            return 1
    return 0

// ---- Lights. They never catch a click, so the floor and the walls below them still do.

/obj/ship/light
    name = "Light"
    icon = 'ShipLights.dmi'
    mouse_opacity = 0
    // Can be changed for each light in the map editor.
    var/light_color = "#EAF4FF"

/obj/ship/light/SavedVars()
    return ..() + list("light_color")

/obj/ship/light/proc/AddLight(state)
    var/image/light = image(icon, state)
    light.dir = dir
    light.color = light_color
    light.plane = plane
    light.layer = layer + 0.00001
    overlays += light

/obj/ship/light/strip
    name = "Light strip"
    icon_state = "strip"
    look = "strip"
    plane = GROUND_PLANE
    layer = 2.05
    var/glow_state = "floor"

/obj/ship/light/strip/Show()
    overlays.Cut()
    AddLight("[look]_light")
    AddGlow(glow_state, light_color, GROUND_PLANE, 2.5)

/obj/ship/light/strip/south
    dir = SOUTH
/obj/ship/light/strip/north
    dir = NORTH
/obj/ship/light/strip/east
    dir = EAST
/obj/ship/light/strip/west
    dir = WEST

/obj/ship/light/strip/corner
    icon_state = "strip_corner"
    look = "strip_corner"
    glow_state = "corner"
    dir = SOUTHEAST
/obj/ship/light/strip/corner/southeast
/obj/ship/light/strip/corner/southwest
    dir = SOUTHWEST
/obj/ship/light/strip/corner/northeast
    dir = NORTHEAST
/obj/ship/light/strip/corner/northwest
    dir = NORTHWEST

/obj/ship/light/strip/curve
    icon_state = "strip_curve"
    look = "strip_curve"
    glow_state = "around"
    dir = SOUTHEAST
/obj/ship/light/strip/curve/southeast
/obj/ship/light/strip/curve/southwest
    dir = SOUTHWEST
/obj/ship/light/strip/curve/northeast
    dir = NORTHEAST
/obj/ship/light/strip/curve/northwest
    dir = NORTHWEST

/obj/ship/light/dots
    name = "Light dots"
    parent_type = /obj/ship/light/strip
    icon_state = "dots"
    look = "dots"
    light_color = "#FFD9A0"
/obj/ship/light/dots/south
    dir = SOUTH
/obj/ship/light/dots/north
    dir = NORTH
/obj/ship/light/dots/east
    dir = EAST
/obj/ship/light/dots/west
    dir = WEST

/obj/ship/light/dots/corner
    icon_state = "dots_corner"
    look = "dots_corner"
    glow_state = "corner"
    dir = SOUTHEAST
/obj/ship/light/dots/corner/southeast
/obj/ship/light/dots/corner/southwest
    dir = SOUTHWEST
/obj/ship/light/dots/corner/northeast
    dir = NORTHEAST
/obj/ship/light/dots/corner/northwest
    dir = NORTHWEST

/obj/ship/light/dots/curve
    icon_state = "dots_curve"
    look = "dots_curve"
    glow_state = "around"
    dir = SOUTHEAST
/obj/ship/light/dots/curve/southeast
/obj/ship/light/dots/curve/southwest
    dir = SOUTHWEST
/obj/ship/light/dots/curve/northeast
    dir = NORTHEAST
/obj/ship/light/dots/curve/northwest
    dir = NORTHWEST

// Place these on a wall.
/obj/ship/light/wall
    name = "Wall light"
    icon = 'ShipWallLights.dmi'
    icon_state = "strip"
    look = "strip"
    plane = GROUND_PLANE
    layer = 2.6
    wall_layer = 2
    // On a wallcap it moves this far towards the wall, so it is not hidden behind the pillar.
    var/tmp/cap_shift = 0
    // "_left" or "_right" for a glow that stops at the open side of a wallcap.
    var/tmp/glow_end = ""

/obj/ship/light/wall/FitWallcap(obj/ship/wallcap/cap)
    if(glow_end)
        return
    glow_end = cap.open_side == WEST ? "_left" : "_right"
    pixel_x = cap.open_side == WEST ? cap_shift : -cap_shift
    Show()

/obj/ship/light/wall/strip

// Only the half that is on the wall.
/obj/ship/light/wall/strip/FitWallcap(obj/ship/wallcap/cap)
    if(!glow_end)
        icon = 'ShipPillars.dmi'
        icon_state = cap.open_side == WEST ? "strip_left" : "strip_right"
    ..()

/obj/ship/light/wall/upright
    cap_shift = 26
    icon_state = "upright"
    look = "upright"

// Many small lights in their own colors. light_color tints them all.
/obj/ship/light/wall/panel
    name = "Instrument panel"
    icon_state = "panel"
    look = "panel"
    light_color = "#FFFFFF"
    cap_shift = 29

/obj/ship/light/wall/Show()
    overlays.Cut()
    // Both go wherever the wall draws this light.
    var/image/light = image(icon, "[icon_state]_light")
    light.color = light_color
    light.plane = FLOAT_PLANE
    light.layer = FLOAT_LAYER
    overlays += light
    AddGlow("wall_[look][glow_end]", light_color, FLOAT_PLANE, FLOAT_LAYER)
    TellWall()

// Built or loaded during the game.
/obj/ship/proc/TellWall()
    if(world.time <= 10)
        return
    var/turf/wall/ship/wall = loc
    if(istype(wall))
        wall.ShowColumn()
    for(var/obj/ship/pillar/pillar in loc)
        pillar.ShowThings()

// ---- An upper edge and a base board, to lay on any wall.

/obj/ship/trim
    name = "Upper edge"
    icon = 'ShipWalls.dmi'
    icon_state = "trim_top"
    mouse_opacity = 0
    plane = GROUND_PLANE
    layer = 2.7
    wall_layer = 4

/obj/ship/trim/top

/obj/ship/trim/base
    name = "Base board"
    icon_state = "trim_base"

/obj/ship/trim/Show()
    TellWall()

/obj/ship/trim/FitWallcap(obj/ship/wallcap/cap)
    icon = 'ShipPillars.dmi'
    icon_state = "[initial(icon_state)]_[cap.trim_end]"

#include "ShipOldNames.dm"
