// Blood on the floor and on walls. Included by Combat.dm.
//
// The rules are Serijas's (27 December):
//   A shot that gets through to the body  leaves a small spray on the tile of whoever was hit.
//                                         Some also squirt a little out behind them. If a wall,
//                                         crate or door is there, it gets the blood instead.
//   A critical hit                        squirts 1 to 3 times out behind them, away from the shooter.
//   Bleeding                              drips a trail. On the same tile it grows into a spray and
//                                         then into a puddle, by how long they stay there. The closer
//                                         they are to dying, the faster it drips and grows.
//   An arm at 0                           lets single droplets fall, up to BLOOD_MAX_DROPLETS, below all
//                                         other blood. They never grow into a puddle.
//   A maimed leg                          leaves a bloody footprint every 3 to 5 steps, and fainter
//                                         ones in between.
//   A lost arm or leg                     squirts now and then to that side of the character.
//   Walking out of a puddle               smears it over to the next tile, in one of four directions.
//                                         The 5 tiles after that get footprints, each one fainter.
//   Every race has its own color, see BloodColor(), and all of them are dark after 2 minutes.
// All of it from arms, legs and other parts ends when medi-gel stops the bleeding (Claude chose).
// Bodies of the dead bleed like everyone else when they are shot, and drip for a moment.
//
// A `pool` is a trail, a spray or a puddle. When it has become a puddle, more blood of the same race
// begins the next pool a little beside it, up to BLOOD_MAX_PUDDLES on a tile. Droplets, smears,
// footprints and squirts lie beside them. What is on a wall or a thing is in its list `blood_marks`, like `shot_holes` in
// ShotHoles.dm, so cleaning later only has to delete what is there. Blood is not saved in a
// Universe.
// Blood is one flat color without shading or outline, so that marks which overlap make new patterns
// (Serijas). Blood.dmi is made by Tools\draw_blood.py out of splatters that Serijas drew, see
// Tools\blood_serijas.txt. It can be redrawn by hand in the same red, #7C1414, and the other colors
// come from the game.

// Dream Maker can put this file before the others in ME5.dme, so it asks for what it needs.
#include "Vision.dm"
#include "Combat.dm"

// ---- How much blood there can be (Serijas). Each of these numbers can be changed on its own, and
// nothing else has to be. When one is reached, new blood takes the place of old blood, except that
// droplets and puddles stay and only get fresh again.

// On one tile: droplets, squirts, and puddles of each race.
#define BLOOD_MAX_DROPLETS 12
#define BLOOD_MAX_SPRAYS 10
#define BLOOD_MAX_PUDDLES 4
// On one wall, crate or door.
#define BLOOD_MAX_WALL 14
// Everywhere together. The oldest disappears first.
#define BLOOD_MAX_TOTAL 1000

// ---- Everything else

// Pixels that the puddles after the first one can lie beside the middle of the tile.
#define PUDDLE_SHIFT 14

// Tenths of a second until blood is dark, and how long the change itself takes at the end.
#define BLOOD_DRIES 1200
#define BLOOD_DARKENS 200
// How bright dark blood still is, in percent.
#define BLOOD_DARK 58
// How red Blood.dmi is drawn.
#define BLOOD_DRAWN 124

// What a pool is.
#define BLOOD_TRAIL 1
#define BLOOD_SPRAY 2
#define BLOOD_PUDDLE 3

// How long someone has to bleed on one tile, in tenths of a second: 6 seconds until a spray and
// 15 until a puddle for someone who is barely hurt, and a third of that shortly before death.
#define SPRAY_AFTER 60
#define PUDDLE_AFTER 150
// Tenths of a second between two drips, barely hurt and shortly before death.
#define DRIP_SLOW 30
#define DRIP_FAST 8
// From this percentage on the way to death the drops are larger.
#define DRIPS_HEAVY_FROM 50
// This many shots into someone on the same tile make a puddle, too.
#define SHOTS_FOR_PUDDLE 4
// Someone who was bleeding when they died goes on for this long.
#define DEAD_BLEED 100
// Tiles with footprints after the smear. For each of them there is a picture with less left of it.
#define BLOOD_STEPS 5
// Tenths of a second between two droplets from one arm, at random between these.
#define DROPLET_FAST 6
#define DROPLET_SLOW 24
// Steps from one fresh footprint of a maimed leg to the next.
#define LEG_STEPS_FEW 3
#define LEG_STEPS_MANY 5
// Tenths of a second between two squirts from a lost arm or leg.
#define SPURT_FAST 30
#define SPURT_SLOW 90
// Percent of the normal hits that squirt a little.
#define MILD_SQUIRTS 50
// Pixels from the middle of a splatter on a wall to its edge.
#define WALL_BLOOD_REACH 20

var/global/list/all_blood = list()

// The color of someone's blood, fresh or dark (Serijas). Any other race bleeds red. The pictures are
// red, and that red is exchanged for these colors.
/proc/BloodColor(race, is_dark = 0)
    var/static/list/colors = list()
    var/static/list/races = list(
        "Human" = list(124, 20, 20),
        "Krogan" = list(152, 56, 14),
        "Salarian" = list(66, 108, 20),
        "Turian" = list(26, 50, 124),
        "Asari" = list(84, 26, 116))
    if(!(race in races))
        race = "Human"
    var/key = "[race] [is_dark]"
    if(!colors[key])
        var/list/drawn = races[race]
        var/share = (is_dark ? BLOOD_DARK : 100) / (100 * BLOOD_DRAWN)
        colors[key] = list(drawn[1] * share, drawn[2] * share, drawn[3] * share, 0, 0, 0, 0, 0, 0)
    return colors[key]

/atom
    var/tmp/list/blood_marks

/obj/effect/blood
    name = "blood"
    icon = 'Blood.dmi'
    density = 0
    mouse_opacity = 0
    // On the floor, above the holes in it, and below everything that lies there.
    plane = GROUND_PLANE
    layer = 2.1
    // Of whoever bled, for the color.
    var/tmp/race = "Human"
    // The wall or thing it is on, if it is not on the floor.
    var/tmp/atom/thing
    var/tmp/dries_at = 0
    var/tmp/is_waiting = 0
    var/tmp/is_dry = 0

/obj/effect/blood/New(place, new_race)
    ..()
    if(new_race)
        race = new_race
    color = BloodColor(race)
    if(all_blood.len >= BLOOD_MAX_TOTAL)
        // Not del(list[1]), see BurnHole().
        var/obj/effect/blood/oldest = all_blood[1]
        del(oldest)
    all_blood += src

/obj/effect/blood/Del()
    all_blood -= src
    if(thing)
        thing:vis_contents -= src
        if(thing.blood_marks)
            thing.blood_marks -= src
    ..()

// Fresh blood was added. Whoever comes into view later only gets the last value of an
// animation, so the change to dark must not begin before its time.
/obj/effect/blood/proc/Wet()
    dries_at = world.time + BLOOD_DRIES - BLOOD_DARKENS
    if(is_dry)
        is_dry = 0
        animate(src, color = BloodColor(race), time = 5)
    if(!is_waiting)
        is_waiting = 1
        spawn(0)
            WaitToDry()

/obj/effect/blood/proc/WaitToDry()
    while(world.time < dries_at)
        sleep(dries_at - world.time)
    is_waiting = 0
    is_dry = 1
    animate(src, color = BloodColor(race, 1), time = BLOOD_DARKENS)

// Blood that was carried here from an old puddle is already dark.
/obj/effect/blood/proc/Begin(from_dry = 0)
    if(!from_dry)
        Wet()
        return
    is_dry = 1
    color = BloodColor(race, 1)

// ---- The pool of a tile

/obj/effect/blood/pool
    layer = 2.11
    var/tmp/stage = 0
    var/tmp/shots = 0
    var/tmp/is_heavy = 0

// The puddle that is freshest, for whoever walks through it, or null.
/proc/FreshPuddle(turf/tile)
    var/obj/effect/blood/pool/best
    for(var/obj/effect/blood/pool/pool in tile)
        if(pool.stage == BLOOD_PUDDLE && (!best || pool.dries_at > best.dries_at))
            best = pool
    return best

// Where new blood of this race goes: the pool that still grows, or the oldest puddle if there can't
// be more of them. Null if there is room for a new one.
/proc/BloodPool(turf/tile, race)
    var/puddles = 0
    var/obj/effect/blood/pool/oldest
    for(var/obj/effect/blood/pool/pool in tile)
        if(pool.race != race)
            continue
        if(pool.stage < BLOOD_PUDDLE)
            return pool
        puddles++
        if(!oldest || pool.dries_at < oldest.dries_at)
            oldest = pool
    return puddles >= BLOOD_MAX_PUDDLES ? oldest : null

// Makes the growing pool of this race on the tile at least as large as this stage.
/proc/SpillBlood(turf/tile, stage, is_heavy = 0, race = "Human")
    if(!isturf(tile) || tile.density)
        return null
    var/obj/effect/blood/pool/pool = BloodPool(tile, race)
    if(!pool)
        pool = new(tile, race)
    pool.Grow(stage, is_heavy)
    return pool

/obj/effect/blood/pool/proc/Grow(new_stage, now_heavy = 0)
    Wet()
    if(new_stage < stage || (new_stage == stage && !(stage == BLOOD_TRAIL && now_heavy && !is_heavy)))
        return
    var/was = stage
    stage = new_stage
    is_heavy = now_heavy
    var/kind = stage == BLOOD_PUDDLE ? "puddle" : stage == BLOOD_SPRAY ? "spray" : is_heavy ? "trail_heavy" : "trail"
    icon_state = "[kind][rand(1, stage == BLOOD_SPRAY ? 8 : is_heavy && stage == BLOOD_TRAIL ? 3 : 4)]"
    // Half of them are mirrored.
    var/side = pick(-1, 1)
    transform = matrix(side, 0, 0, 0, 1, 0)
    if(!was)
        pixel_x = rand(-6, 6)
        pixel_y = rand(-3, 3)
    if(stage != BLOOD_PUDDLE)
        return
    // Smears begin in the middle, so the first puddle lies there. The others overlap it.
    var/is_first = 1
    for(var/obj/effect/blood/pool/other in loc)
        if(other != src && other.race == race && other.stage == BLOOD_PUDDLE)
            is_first = 0
    pixel_x = is_first ? 0 : PuddleShift(PUDDLE_SHIFT, WEST, EAST)
    pixel_y = is_first ? 0 : PuddleShift(round(PUDDLE_SHIFT / 2), SOUTH, NORTH)
    // It spreads in steps, and every pixel stays as large as it is.
    flick("[icon_state]_grow", src)

// To one of two sides at random, but not onto a wall or thing.
/obj/effect/blood/pool/proc/PuddleShift(reach, low_way, high_way)
    var/shift = rand(-reach, reach)
    var/turf/beside = get_step(src, shift < 0 ? low_way : high_way)
    return beside && !BloodStop(beside) ? shift : 0

// ---- Droplets, which never grow

/obj/effect/blood/droplet
    // Below all other blood.
    layer = 2.09

/proc/DropBlood(turf/tile, race)
    if(!isturf(tile) || tile.density)
        return null
    var/list/droplets = list()
    for(var/obj/effect/blood/droplet/other in tile)
        droplets += other
    if(droplets.len >= BLOOD_MAX_DROPLETS)
        // One of them stays fresh.
        var/obj/effect/blood/droplet/old = pick(droplets)
        if(old.race == race)
            old.Wet()
        return null
    var/obj/effect/blood/droplet/droplet = new(tile, race)
    droplet.icon_state = "droplet[rand(1, 12)]"
    droplet.pixel_x = rand(-26, 26)
    droplet.pixel_y = rand(-26, 12)
    droplet.transform = matrix(pick(-1, 1), 0, 0, 0, 1, 0)
    droplet.Begin()
    return droplet

// ---- Bleeding

/mob/player
    // How long the character has been bleeding on this tile. Counts 100 for each tenth of a
    // second, and up to 300 close to death.
    var/tmp/blood_spilled = 0
    var/tmp/turf/blood_tile
    var/tmp/next_drip = 0
    var/tmp/dead_bleed_until = 0
    var/tmp/next_droplet = 0
    var/tmp/next_spurt = 0
    // Tiles that still get footprints, whether they come from an old puddle, and whose blood it is.
    var/tmp/bloody_steps = 0
    var/tmp/are_steps_dry = 0
    var/tmp/steps_race
    // "steps" for both feet, "left" or "right".
    var/tmp/steps_kind = "steps"
    // Until a maimed leg leaves the next fresh footprint.
    var/tmp/leg_steps = 0

// How far someone is on the way to death, in whole percent.
/mob/player/proc/NearDeath()
    if(IsDead())
        return 100
    . = 100 - round(100 * TotalHealth() / MaxHealth(), 1)
    // At 100% Stress the heart stops.
    if(IsBleedingOut())
        . = max(., round(stress, 1))
    for(var/part in body_health)
        if(IsVital(part))
            // From full health to a fatal wound.
            . = max(., round(100 * (body_max[part] - body_health[part] + body_excess[part]) / (body_max[part] + FatalDamage(part)), 1))
    return min(100, .)

// Called by Die().
/mob/player/proc/KeepDripping()
    dead_bleed_until = world.time + DEAD_BLEED

// Whether this part of the living bleeds. For someone who just died it is every part that is lost.
/mob/player/proc/IsBleedingFrom(part)
    return IsDead() ? world.time < dead_bleed_until && IsLost(part) : (part in bleeding_parts)

// Called by CombatTick().
/mob/player/proc/TendBlood()
    if(is_ghosting || !isturf(loc) || (!bleeding_parts.len && world.time >= dead_bleed_until))
        return
    DripFromArms()
    SpurtFromLimbs()
    // Arms only let droplets fall. Everything else makes a trail.
    if(!IsDead() && !length(bleeding_parts - list("left_arm", "right_arm")))
        return
    var/obj/effect/blood/pool/pool = BloodPool(loc, race)
    if(loc != blood_tile)
        blood_tile = loc
        blood_spilled = 0
    if(pool && pool.stage == BLOOD_SPRAY)
        // From here it only takes the rest of the time.
        blood_spilled = max(blood_spilled, SPRAY_AFTER * 100)
    var/near = NearDeath()
    blood_spilled += COMBAT_TICK * (100 + 2 * near)
    var/stage = blood_spilled >= PUDDLE_AFTER * 100 ? BLOOD_PUDDLE : blood_spilled >= SPRAY_AFTER * 100 ? BLOOD_SPRAY : BLOOD_TRAIL
    var/grows = stage > BLOOD_TRAIL && (!pool || pool.stage < stage)
    if(!grows && world.time < next_drip)
        return
    next_drip = world.time + DRIP_SLOW - round((DRIP_SLOW - DRIP_FAST) * near / 100, 1)
    SpillBlood(loc, stage, near >= DRIPS_HEAVY_FROM, race)
    if(stage == BLOOD_PUDDLE)
        // The next pool begins from nothing.
        blood_spilled = 0

/mob/player/proc/DripFromArms()
    var/arms = IsBleedingFrom("left_arm") + IsBleedingFrom("right_arm")
    if(!arms || world.time < next_droplet)
        return
    next_droplet = world.time + round(rand(DROPLET_FAST, DROPLET_SLOW) / arms, 1)
    DropBlood(loc, race)

// Where an arm or leg is gone, blood squirts out to that side of the character now and then.
/mob/player/proc/SpurtFromLimbs()
    if(world.time < next_spurt)
        return
    var/list/limbs = list()
    for(var/part in list("left_arm", "right_arm", "left_leg", "right_leg"))
        if(IsLost(part) && IsBleedingFrom(part))
            limbs += part
    if(!limbs.len)
        return
    next_spurt = world.time + round(rand(SPURT_FAST, SPURT_SLOW) / limbs.len, 1)
    var/limb = pick(limbs)
    var/way = SideOf(limb)
    if(BloodPath(loc, way))
        SquirtBlood(loc, way, race, pick("single", "single", "vee", "dotted", "dotted", "far"))
        return
    var/atom/surface = BloodSurface(loc, way)
    if(surface)
        var/list/heights = ShotHeights()
        var/list/range = heights[limb]
        surface.SplashBlood(src, PercentHeight(IsFlat() ? rand(4, 14) : rand(range[1], range[2])))

// The direction this arm or leg points to. Facing south, the right one is on the west side.
/mob/player/proc/SideOf(limb)
    var/facing = dir
    if(facing & (facing - 1))
        facing &= EAST | WEST
    return turn(facing, (limb in list("right_arm", "right_leg")) ? -90 : 90)

// ---- Hits. Called by TakeDamage() when something gets past barrier and armor.

/mob/player/proc/SprayBlood()
    var/obj/effect/blood/pool/pool = SpillBlood(loc, BLOOD_SPRAY, 0, race)
    if(!pool)
        return
    pool.shots++
    if(pool.shots >= SHOTS_FOR_PUDDLE)
        pool.Grow(BLOOD_PUDDLE)

// Called by Fire() for a shot that got through.
/mob/player/proc/SplatterBehind(mob/player/shooter, is_critical)
    if(!isturf(loc))
        return
    var/angle = loc == shooter.loc ? DirectionAngle(shooter.dir) : AngleTo(x - shooter.x, y - shooter.y)
    var/way = turn(NORTH, -45 * round(angle / 45, 1))
    var/count = is_critical ? rand(1, 3) : 1
    var/turf/behind = BloodPath(loc, way)
    if(!behind)
        var/atom/surface = BloodSurface(loc, way)
        if(surface)
            for(var/i in 1 to count)
                surface.SplashBlood(src, shooter.ShotHeight())
        return
    if(!is_critical)
        if(prob(MILD_SQUIRTS))
            SquirtBlood(loc, way, race, pick("single", "vee", "dotted"))
        return
    SquirtBlood(loc, way, race, pick("burst", "burst", "burst", "far", "vee", "dotted"))
    if(count >= 2)
        // To one side, or once more straight on.
        var/beside_way = turn(way, pick(-45, 45))
        SquirtBlood(loc, BloodPath(loc, beside_way) ? beside_way : way, race)
    if(count >= 3)
        SquirtBlood(BloodPath(behind, way) ? behind : loc, way, race)

// What blood can't fly past on this tile, or null.
/proc/BloodStop(turf/tile)
    return IsBlocking(tile) || CoverOn(tile)

// The next tile in this direction, or null if something is in the way.
/proc/BloodPath(turf/from, way)
    var/turf/next = get_step(from, way)
    if(!next || BloodStop(next))
        return null
    // Not through the gap between two corners.
    if((way & (way - 1)) && BloodStop(get_step(from, way & (NORTH | SOUTH))) && BloodStop(get_step(from, way & (EAST | WEST))))
        return null
    return next

// The wall or thing there that can show blood, or null.
/proc/BloodSurface(turf/from, way)
    for(var/direction in list(way, way & (NORTH | SOUTH), way & (EAST | WEST)))
        var/turf/tile = direction ? get_step(from, direction) : null
        var/atom/stop = tile ? BloodStop(tile) : null
        if(stop && stop.HoleArea())
            return stop
    return null

// Blood that squirted out of someone. The kinds are "burst", which is the heavy one, "single", "vee",
// "dotted" and "far". The last one goes on over the next tile as "far_end".
/obj/effect/blood/cone
    var/tmp/kind

// From this tile onto the next one in this direction. Null if something is in the way.
/proc/SquirtBlood(turf/from, way, race, kind)
    var/turf/tile = BloodPath(from, way)
    if(!tile)
        return null
    if(!kind)
        kind = pick("burst", "single", "vee", "dotted", "far")
    // The far ones are drawn for four directions, and need the space.
    var/turf/end
    if(kind == "far")
        end = (way & (way - 1)) ? null : BloodPath(tile, way)
        if(!end)
            kind = "single"
    var/number = rand(1, 4)
    // Straight ones can be mirrored.
    var/matrix/mirror = matrix()
    if(way == NORTH || way == SOUTH)
        mirror = matrix(pick(-1, 1), 0, 0, 0, 1, 0)
    else if(way == EAST || way == WEST)
        mirror = matrix(1, 0, 0, 0, pick(-1, 1), 0)
    var/aside_x = rand(-4, 4)
    var/aside_y = rand(-4, 4)
    . = AddCone(tile, way, race, kind, number, mirror, aside_x, aside_y)
    if(end)
        AddCone(end, way, race, "far_end", number, mirror, aside_x, aside_y)

/proc/AddCone(turf/tile, way, race, kind, number, matrix/mirror, aside_x, aside_y)
    var/list/cones = list()
    for(var/obj/effect/blood/cone/other in tile)
        cones += other
    if(cones.len >= BLOOD_MAX_SPRAYS)
        var/obj/effect/blood/cone/old = pick(cones)
        del(old)
    var/obj/effect/blood/cone/cone = new(tile, race)
    cone.kind = kind
    cone.icon_state = "[kind][number]"
    cone.dir = way
    cone.transform = mirror
    cone.pixel_x = aside_x
    cone.pixel_y = aside_y
    cone.Begin()
    return cone

// At the height of the shot, on the side of this wall or thing that the body stands at.
/atom/proc/SplashBlood(mob/player/body, height)
    var/size = world.icon_size
    var/list/spot = HoleSpot(src, body.loc, (body.x - 0.5) * size + rand(-14, 14), (body.y - 0.5) * size + rand(-14, 14), height)
    if(!spot)
        return null
    // Can be the next piece of the same wall.
    var/atom/thing = spot[1]
    var/list/area = thing.HoleArea()
    var/turf/tile = TurfOf(thing)
    if(!thing.blood_marks)
        thing.blood_marks = list()
    else if(thing.blood_marks.len >= BLOOD_MAX_WALL)
        var/obj/effect/blood/oldest = thing.blood_marks[1]
        del(oldest)
    var/obj/effect/blood/mark = new(null, body.race)
    mark.thing = thing
    mark.icon_state = "wall[rand(1, 8)]"
    // Above the holes in it, but still below the light of a door.
    mark.plane = thing.plane
    mark.layer = thing.layer + 0.00007
    mark.pixel_x = InsideArea(spot[2] - (tile.x - 1) * size, area[1], area[3]) - size / 2
    mark.pixel_y = InsideArea(spot[3] - (tile.y - 1) * size, area[2], area[4]) - size / 2
    mark.transform = matrix(pick(-1, 1), 0, 0, 0, 1, 0)
    if(!thing.ShowsHoles())
        mark.alpha = 0
    thing:vis_contents += mark
    thing.blood_marks += mark
    mark.Begin()
    return mark

// Moves the middle of a splatter so far in that nothing hangs over the edge.
/proc/InsideArea(place, lowest, highest)
    var/reach = min(WALL_BLOOD_REACH, round((highest - lowest) / 2))
    return round(max(lowest + reach, min(highest - reach, place)), 1)

// ---- Carried along by feet. Called by Move() after every step.

/obj/effect/blood/floor_mark
    layer = 2.12
    // "smear_out", "smear_in", "steps", "left" or "right". The first two belong together, over the edge of a tile.
    var/tmp/kind
    var/tmp/wear = 1

/mob/player/proc/DragBlood(turf/start)
    if(is_ghosting || !isturf(loc) || !isturf(start) || get_dist(start, src) != 1)
        return
    var/way = get_dir(start, src)
    if(way & (way - 1))
        way &= EAST | WEST
    var/obj/effect/blood/pool/pool = FreshPuddle(start)
    if(pool)
        bloody_steps = BLOOD_STEPS
        steps_kind = "steps"
        steps_race = pool.race
        are_steps_dry = pool.is_dry
        var/number = rand(1, 3)
        MarkFloor(start, "smear_out", number, way, 1, are_steps_dry, steps_race)
        MarkFloor(loc, "smear_in", number, way, 1, are_steps_dry, steps_race)
        return
    BleedOnFoot()
    if(bloody_steps <= 0)
        return
    // Whoever crawls has no footprints.
    MarkFloor(loc, IsProne() ? "smear_in" : steps_kind, rand(1, 3), way, 1 + BLOOD_STEPS - bloody_steps, are_steps_dry, steps_race)
    bloody_steps--

// A maimed leg makes its foot bloody again every few steps. Until then the prints get fainter.
/mob/player/proc/BleedOnFoot()
    var/is_left = IsMaimed("left_leg") && IsBleedingFrom("left_leg")
    var/is_right = IsMaimed("right_leg") && IsBleedingFrom("right_leg")
    if(!is_left && !is_right)
        return
    leg_steps--
    // Blood from a puddle on both feet comes first.
    if(leg_steps > 0 || (bloody_steps > 0 && steps_kind == "steps" && !(is_left && is_right)))
        return
    leg_steps = rand(LEG_STEPS_FEW, LEG_STEPS_MANY)
    bloody_steps = BLOOD_STEPS
    are_steps_dry = 0
    steps_race = race
    steps_kind = is_left && is_right ? "steps" : is_left ? "left" : "right"

// One of each kind, direction and race on a tile is enough.
// It is whole at 1, and least is left of it at BLOOD_STEPS.
/proc/MarkFloor(turf/tile, kind, number, way, wear, from_dry, race)
    for(var/obj/effect/blood/floor_mark/other in tile)
        if(other.kind == kind && other.dir == way && other.race == race)
            if(wear < other.wear)
                other.wear = wear
                other.icon_state = "[kind][number]_[wear]"
            if(!from_dry)
                other.Wet()
            return other
    var/obj/effect/blood/floor_mark/mark = new(tile, race)
    mark.kind = kind
    mark.wear = wear
    mark.icon_state = kind == "smear_out" ? "[kind][number]" : "[kind][number]_[wear]"
    mark.dir = way
    mark.Begin(from_dry)
    return mark
