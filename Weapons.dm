// Guns, heat and thermal clips, and the path of a shot. Included by Combat.dm.
//
// Thermal clips store heat (Serijas). Every shot first pushes the heat the gun has right now
// into the clip, and then heats the gun. So a hot gun fills its clip much faster than a cool
// one. R vents the gun: the clip takes all of its heat, and then cools at twice the speed for
// as long as the gun alone would have needed. At its own limit, max_heat, the clip locks the
// gun for OVERHEAT_PAUSE and does the same by itself.
// A clip that reaches CLIP_MAX_HEAT is overheated: it takes no more heat and does not lock the
// gun any more, until it is completely cold, after 5 minutes. Without a clip, or with an
// overheated one, a gun at its limit blows up. The panel warns of that, see Danger().
// Ctrl+R throws the clip out, and R puts the coolest one into a gun without a clip.
// Heat is always a whole number.
//
// Shots reach their goal at once. Before a shot leaves the gun, its accuracy is rolled from
// 1 to 100 (Serijas), see PRECISION below. TraceShot() then follows it, and decides who is
// in its way and whether a wall or cover stops it. Shots are hot plasma: nothing bounces
// off, they burn holes instead, see ShotHoles.dm.
// The Mantis reaches its limit with every shot, so it locks each time, and without a clip that
// takes the heat its next shot blows it up. The Incisor fires bursts, see FireBurst().
// The pictures are drawn by Tools\draw_weapon_models.py, the barrel to the right, with one
// state for each model: Weapons.dmi, 64 x 64, for the map, and WeaponModels.dmi, 128 x 64,
// for the inventory panel. Those in the hands of a character are in HeldGun.dm.

#define OVERHEAT_PAUSE 40
#define RELOAD_TIME 12
// How loud the steam of a gun at its limit is, and of the coolest one.
#define STEAM_LOUDEST 40
#define STEAM_QUIETEST 12
#define CLIP_MAX_HEAT 1000
// Tenths of a second until a clip loses 1 heat. A full one needs 3000, which is 5 minutes.
#define CLIP_COOLING_TIME 3
// Without a clip that takes the heat, the panel warns from these percents of the limit on.
#define DANGER_THROBS 25
#define DANGER_SIGN 70
// The gun breaks into pieces. Without splinters it would be DAMAGE_BLUNT.
#define DETONATION_DESTROYS DAMAGE_SHRAPNEL
#define DETONATION_DAMAGE 35
#define DETONATION_NEARBY 15

// PRECISION (Serijas): the accuracy of a shot is a random number from 1 to 100. Up to the
// Precision of the character it is a guaranteed hit, above CRIT_ABOVE a critical hit with
// CRIT_FACTOR times the damage. Everything between flips a coin: either it still hits, but
// only with GRAZE_FACTOR times the damage, or it is a miss, which flies past and hits
// nobody. With 40% Precision, 1 to 40 hit, 41 to 90 flip the coin and 91 to 100 are
// critical. One pull of the trigger is one roll, also for all pellets of a shotgun.
#define BASE_PRECISION 40
// Points more for a target 1, 2 and 3 tiles away (Serijas), up to 100 in total. They come on
// top of whatever moving, being under fire and Stress have left.
#define CLOSE_PRECISION list(50, 40, 30)
// Precision sinks while the character moves and while they are under fire, and climbs back
// afterwards (Serijas). These are the most points each of the two takes. Being under fire
// takes its share by the suppression, all of it at 100.
#define MOVING_COSTS 15
#define UNDER_FIRE_COSTS 15
// Percent of that per second: down in 1 second, back up in 2.
#define PRECISION_SINKS 100
#define PRECISION_CLIMBS 50
// It does not sink below this.
#define LOWEST_PRECISION 10
// Meanwhile a graze flips the coin once more, and the second flip counts (Serijas). That is
// 1 graze for 3 misses. With 1 here, every graze does that, also of someone who stands still.
#define ALWAYS_REROLL_GRAZES 0
// Stress makes the hands shake (Serijas): from STRESS_SHAKES_FROM percent on it sinks the
// Precision evenly, by this many points at 100%. This has no part in the second coin flip.
#define STRESS_COSTS 15
#define STRESS_SHAKES_FROM 50
// Above this much Stress venting the gun with R can fail (Serijas), with this chance in
// percent. The next try always works.
#define FUMBLES_ABOVE 80
#define FUMBLE_CHANCE 40
#define CRIT_ABOVE 90
#define CRIT_FACTOR 2
#define GRAZE_FACTOR 0.5
// Tenths of a second until the chat tells of another graze, or another miss, by the same
// shooter at the same person, so an automatic rifle does not fill it. Critical hits are
// always told.
#define SHOT_MESSAGE_PAUSE 10
// Pixels between the middle of the body and a shot that misses it. Up close the farthest is
// less, or the shot would not seem to leave the gun straight ahead.
#define MISS_NEAREST 36
#define MISS_FARTHEST 60

// Spread is for shots without a person below the mouse, for shots around cover without
// looking, and for all pellets of a shotgun but the first. A single shot at a person only
// goes by its accuracy, and there moving and suppression lower the Precision instead.
// These degrees are added to the spread.
#define SPREAD_BLIND 22
#define SPREAD_MOVING 4
#define SPREAD_SUPPRESSED 6

// The blast of a shotgun (Serijas): a hit from at most BLAST_REACH tiles away throws the
// target 1 tile back and turns it away from the shooter. A critical hit also throws it to the
// floor, see ThrowBack(). A graze is too weak for that.
#define BLAST_REACH 2
// Tenths of a second the picture needs for that tile.
#define THROW_TIME 2
// And for how long the mouse does not turn the target back to someone, see Facing.dm.
#define THROW_TURNS 10

// Pixels. Characters stand in the middle of their tile and are as wide as this.
#define SHOT_REACH 1000
#define BODY_RADIUS 22
#define NEAR_MISS 88
// How high a gun is held, in pixels above the middle of the tile. A body begins half a
// tile lower, so this is at 44% of its height.
#define GUN_HEIGHT 24
#define BODY_HEIGHT 128
// How far the muzzle reaches around the corner of a wall.
#define CORNER_REACH 52
// And how far along its side.
#define CORNER_AHEAD 40
// To the left and right without a wall to lean at. Stays on the own tile.
#define LEAN_REACH 28
// Degrees to both sides that should be free, too.
#define AIM_ROOM 3
// A mouse closer than this to the character only gives the direction.
#define AIM_NEAR 96
// Tenths of a second. A click this shortly before the gun is ready still counts.
#define CLICK_KEEPS 4
// Tenths of a second to holster any gun. To draw one takes the draw_time of the gun. The reticle
// needs as long to open or to fall into place (Serijas), and nobody can fire before that.
#define HOLSTER_TIME 3

#include "HeldGun.dm"

// ---- Thermal clips

/obj/item/thermal_clip
    name = "Thermal clip"
    desc = "It takes up the heat of a gun."
    icon_state = "clip"
    var/heat = 0
    // It was full, and is of no use until it is cold.
    var/is_overheated = 0
    var/tmp/heat_time = 0
    // Cools twice as fast until then.
    var/tmp/boost_until = 0
    // Tenths of a second that were not enough for another point.
    var/tmp/spare_time = 0

/obj/item/thermal_clip/New()
    ..()
    heat_time = world.time

/obj/item/thermal_clip/SavedVars()
    Heat()
    return ..() + list("heat", "is_overheated")

/obj/item/thermal_clip/Restored()
    ..()
    // Older saves have decimals.
    heat = round(heat, 1)
    heat_time = world.time
    ShowHeat()

// The heat now. Nothing runs while a clip cools down.
/obj/item/thermal_clip/proc/Heat()
    var/passed = world.time - heat_time
    // Time with the double speed counts twice.
    passed += max(0, min(world.time, boost_until) - heat_time) + spare_time
    heat_time = world.time
    var/lost = round(passed / CLIP_COOLING_TIME)
    spare_time = passed - lost * CLIP_COOLING_TIME
    heat = max(0, heat - lost)
    if(!heat)
        spare_time = 0
        is_overheated = 0
    return heat

/obj/item/thermal_clip/proc/IsOverheated()
    Heat()
    return is_overheated

// What does not fit any more is lost.
/obj/item/thermal_clip/proc/TakeHeat(amount)
    if(IsOverheated())
        return
    heat = min(CLIP_MAX_HEAT, heat + amount)
    if(heat >= CLIP_MAX_HEAT)
        is_overheated = 1
        // From here on it takes exactly the 5 minutes.
        boost_until = 0
        spare_time = 0
        ShowHeat()

// Twice the speed for this many tenths of a second.
/obj/item/thermal_clip/proc/CoolFaster(duration)
    if(!IsOverheated())
        boost_until = max(boost_until, world.time + duration)

/obj/item/thermal_clip/proc/ShowHeat()
    icon_state = IsOverheated() ? "clip_hot" : "clip"
    if(is_overheated)
        // Until it can be used again.
        spawn(heat * CLIP_COOLING_TIME + 5)
            if(icon_state == "clip_hot")
                ShowHeat()

/obj/item/thermal_clip/LookText()
    var/state = "It is cold."
    if(IsOverheated())
        var/seconds = round(heat * CLIP_COOLING_TIME / 10, 1)
        state = "It is overheated and of no use for another [seconds] second[seconds == 1 ? "" : "s"]."
    else if(heat > 0)
        state = "It holds [heat] of [CLIP_MAX_HEAT] heat."
    return "[html_encode(desc)] [state]"

// All that a gun can take.
/mob/player/proc/UsableClips()
    var/list/clips = list()
    for(var/obj/item/thermal_clip/clip in CarriedThings())
        if(!clip.IsOverheated())
            clips += clip
    return clips

/mob/player/proc/CoolestClip()
    var/obj/item/thermal_clip/best
    for(var/obj/item/thermal_clip/other in UsableClips())
        if(!best || other.heat < best.heat)
            best = other
    return best

// ---- Guns

/obj/item/weapon
    name = "Weapon"
    icon = 'Weapons.dmi'
    take_action = "Equip"
    fits = "primary"
    grid_w = 4
    grid_h = 2
    var/damage = 10
    // Shots per pull of the trigger that leave the barrel together.
    var/pellets = 1
    var/fire_delay = 4
    var/is_automatic = 0
    // The heat of a shot, what the gun loses by itself per second, and its limit. Whole
    // numbers. A cold clip should last for a few times from cold to the limit.
    var/shot_heat = 3
    var/cooling = 1
    var/max_heat = 40
    // Degrees to either side, cool and after long bursts.
    var/spread = 1.5
    var/spread_bloom = 8
    // How much one shot adds to the bloom, from 0 to 1, and how fast it goes back.
    var/bloom_shot = 0.2
    var/bloom_rest = 1.4
    // Percent for everyone the shots pass closely.
    var/suppressing = 8
    // How many pixels one pull of the trigger throws the reticle back, see PointerSway.dm.
    var/recoil = 0
    // Shots one after another for one pull of the trigger, and the tenths of a second between
    // them. Every one has its own accuracy. The heat and the recoil come once, after the last,
    // so the reticle stays on the target until then.
    var/burst = 1
    var/burst_delay = 1
    // Its hits throw people back, see BLAST_REACH.
    var/throws_back = 0
    var/sound_name = "pistol"
    var/sound_volume = 70
    // How many tiles far its shot and its impact_sound are heard. Farther also means louder there.
    var/sound_reach = SOUND_REACH
    // A heavy hit with a sound of its own, on walls and on people. Null for none.
    var/impact_sound
    // Of drawing it. Null for "draw_" and the sound_name.
    var/draw_sound
    // Tenths of a second to draw it. The sounds for drawing in Tools\make_sounds.py are made to
    // end with it, so change both.
    var/draw_time = 5

    // How many tiles from the character the player can see while aiming, see Camera.dm. 7 for
    // pistols, rifles and shotguns, 15 for sniper rifles (Serijas).
    var/view_reach = 7

    // Pixels from the place the gun turns around in the hands to its muzzle: from the side, facing
    // north and facing south. Tools\draw_held_weapons.py prints them.
    var/tmp/list/held_reach = list(44, 30, 30)

    // From 0 to max_heat.
    var/heat = 0
    var/is_wrecked = 0
    var/tmp/obj/item/thermal_clip/clip
    var/tmp/heat_time = 0
    var/tmp/bloom_time = 0
    var/tmp/bloom = 0
    var/tmp/next_shot = 0
    // DAMAGE_BLUNT bursts maimed parts of the body, DAMAGE_SHARP cuts them off, and null
    // leaves them whole. See Health.dm.
    var/destroys
    // Person = damage of all pellets of the shot that is being fired.
    var/tmp/list/hits
    // Person = where the pellets of that shot have struck their barrier, see ShieldSpot().
    var/tmp/list/shield_spots
    // The pellets of one shot make the sound of the impact only once.
    var/tmp/has_sizzled = 0
    // No shot before this time, because the clip has locked the gun.
    var/tmp/overheated_until = 0
    // While heat goes into the clip, the bar in the panel sinks instead of jumping to 0
    // (Serijas): from this much heat, until then, and for how long. See HeatShown().
    var/tmp/sinks_from = 0
    var/tmp/sinks_until = 0
    var/tmp/sink_time = 1
    // Who vents it with R right now. Then it goes by how far that is.
    var/tmp/mob/player/vented_by
    // Tenths of a second until a locked gun lets off steam, so its shot can fade first.
    var/steam_waits = 0

// The kinds of guns. In the game there are only models of them, below. A new model takes
// everything from its kind and names only what is different. It also needs a state in both
// picture files, a line in WeaponModels(), and its pictures and held_reach for the hands, see
// HeldGun.dm.

/obj/item/weapon/pistol
    name = "Pistol"
    desc = "A semi-automatic heavy pistol."
    icon_state = "predator"
    fits = "sidearm,primary"
    grid_w = 2
    grid_h = 1
    damage = 18

/obj/item/weapon/rifle
    name = "Assault rifle"
    desc = "An assault rifle."
    icon_state = "avenger"
    damage = 20
    fire_delay = 2
    is_automatic = 1
    shot_heat = 1
    max_heat = 25
    spread = 2.2
    spread_bloom = 13
    bloom_shot = 0.11
    suppressing = 7
    sound_name = "rifle"
    draw_time = 7

/obj/item/weapon/shotgun
    name = "Shotgun"
    desc = "A shotgun."
    icon_state = "katana"
    damage = 9
    pellets = 6
    fire_delay = 10
    shot_heat = 20
    cooling = 4
    max_heat = 100
    spread = 7
    spread_bloom = 6
    bloom_shot = 0.6
    suppressing = 4
    // Three times what it was at first (Serijas).
    recoil = 60
    throws_back = 1
    sound_name = "shotgun"
    draw_time = 8
    destroys = DAMAGE_BLUNT

// Players look further with it (Serijas), see Camera.dm.
/obj/item/weapon/sniper
    name = "Sniper rifle"
    desc = "A sniper rifle."
    icon_state = "mantis"
    grid_w = 5
    view_reach = 15
    damage = 100
    fire_delay = 10
    spread = 1
    spread_bloom = 8
    bloom_shot = 0.5
    suppressing = 15
    // 3.5 times the 20 that shotguns had at first (Serijas).
    recoil = 70
    sound_name = "mantis"
    draw_sound = "draw_sniper"
    draw_time = 9

// ---- Models

/proc/WeaponModels()
    var/static/list/models = list(
        "Predator" = /obj/item/weapon/pistol/predator,
        "Carnifex" = /obj/item/weapon/pistol/carnifex,
        "Avenger" = /obj/item/weapon/rifle/avenger,
        "Mattock" = /obj/item/weapon/rifle/mattock,
        "Katana" = /obj/item/weapon/shotgun/katana,
        "Claymore" = /obj/item/weapon/shotgun/claymore,
        "Mantis" = /obj/item/weapon/sniper/mantis,
        "Incisor" = /obj/item/weapon/sniper/incisor)
    return models

// The first three have the values of their kind.
/obj/item/weapon/pistol/predator
    name = "Predator"
    held_reach = list(35, 30, 16)
    desc = "The M-3 Predator, a semi-automatic heavy pistol. Accurate, and slow to overheat."

// Its damage is the least that maims the head of a Krogan, see Health.dm.
/obj/item/weapon/pistol/carnifex
    name = "Carnifex"
    held_reach = list(37, 31, 19)
    desc = "The M-6 Carnifex, a slow heavy pistol. Its shots are strong enough for the skull of a Krogan."
    icon_state = "carnifex"
    damage = 28
    fire_delay = 8
    shot_heat = 7
    cooling = 2
    max_heat = 50
    spread = 2
    spread_bloom = 10
    bloom_shot = 0.35
    suppressing = 10

/obj/item/weapon/rifle/avenger
    name = "Avenger"
    desc = "The M-8 Avenger, a fully automatic assault rifle. Short bursts keep it steady, long ones keep heads down."

/obj/item/weapon/rifle/mattock
    name = "Mattock"
    held_reach = list(44, 27, 27)
    desc = "The M-96 Mattock, a semi-automatic assault rifle. One strong shot for every pull of the trigger."
    icon_state = "mattock"
    damage = 30
    fire_delay = 3
    is_automatic = 0
    shot_heat = 4
    cooling = 2
    max_heat = 50
    spread = 2
    spread_bloom = 10
    bloom_shot = 0.2
    suppressing = 8

/obj/item/weapon/shotgun/katana
    name = "Katana"
    desc = "The M-23 Katana, a shotgun. Brutal in the same room, and of little use across a hangar."

/obj/item/weapon/shotgun/claymore
    name = "Claymore"
    held_reach = list(44, 32, 32)
    desc = "The M-300 Claymore, a heavy shotgun. One blast can take off an arm, and the third overheats it."
    icon_state = "claymore"
    damage = 10
    pellets = 8
    fire_delay = 20
    shot_heat = 60
    cooling = 5
    max_heat = 150
    spread = 8
    suppressing = 5

// Serijas: one shot, then it has to cool, and 10 shots at most for a clip. So every shot
// reaches the limit. The high cooling only means that the clip gets no long boost from it:
// 10 shots without a rest have to fill it, although it cools a little between them.
/obj/item/weapon/sniper/mantis
    name = "Mantis"
    held_reach = list(44, 33, 33)
    desc = "The M-92 Mantis, a single-shot sniper rifle. One shot kills through any skull, and then it has to cool."
    shot_heat = 125
    cooling = 125
    max_heat = 125
    sound_volume = 100
    sound_reach = 40
    impact_sound = "mantis_impact"
    steam_waits = 10

// Serijas: bursts of 3, 15 shots until it is hot, and 3 reloads before the clip overheats. The
// heat is that of a burst. The fifth reaches the limit, and the clip fills up with the fourth
// 15 shots.
/obj/item/weapon/sniper/incisor
    name = "Incisor"
    held_reach = list(44, 31, 31)
    desc = "The M-29 Incisor, a sniper rifle that fires bursts of three. The recoil only comes after the third shot."
    icon_state = "incisor"
    damage = 25
    burst = 3
    fire_delay = 12
    shot_heat = 26
    cooling = 2
    max_heat = 105
    bloom_shot = 0.15
    suppressing = 6
    sound_name = "incisor"

/obj/item/weapon/NameInText()
    return name

/obj/item/weapon/PanelPicture()
    return GearPicture('WeaponModels.dmi', icon_state)

/obj/item/weapon/New()
    ..()
    heat_time = world.time
    bloom_time = world.time
    clip = new(src)

/obj/item/weapon/SavedVars()
    return ..() + list("heat", "is_wrecked", "radial_place")

/obj/item/weapon/Restored()
    ..()
    // In older saves the limit was 100 for every gun, and heat had decimals.
    heat = min(max_heat - 1, round(heat, 1))
    heat_time = world.time
    bloom_time = world.time
    clip = locate() in src

/obj/item/weapon/LookText()
    return "[html_encode(desc)][is_wrecked ? " This one is wrecked." : ""]"

// Heat and bloom go back. Called all the time, but it can be called whenever.
/obj/item/weapon/proc/Cool()
    bloom = max(0, bloom - (world.time - bloom_time) / 10 * bloom_rest)
    bloom_time = world.time
    if(heat <= 0)
        heat_time = world.time
        return
    // Only whole points. The rest of the time counts for the next one.
    var/lost = round((world.time - heat_time) * cooling / 10)
    if(lost < 1)
        return
    heat = max(0, heat - lost)
    heat_time += lost * 10 / cooling

// Is there a clip that takes the heat and locks the gun at its limit?
/obj/item/weapon/proc/IsProtected()
    return clip && !clip.IsOverheated()

// What the panel warns of: 1 when the card throbs red, 2 with the sign on it, too.
/obj/item/weapon/proc/Danger()
    if(is_wrecked || IsProtected())
        return 0
    // The very next shot blows it up, however cool it is.
    if(shot_heat >= max_heat)
        return 2
    var/percent = heat * 100 / max_heat
    return percent >= DANGER_SIGN ? 2 : percent >= DANGER_THROBS ? 1 : 0

// The clip takes all of the heat.
/obj/item/weapon/proc/Vent()
    Cool()
    clip.TakeHeat(heat)
    clip.CoolFaster(round(heat * 10 / cooling, 1))
    heat = 0

// From now on the bar turns blue and sinks to 0 within this time.
/obj/item/weapon/proc/SinkHeat(amount, time)
    sinks_from = amount
    sink_time = time
    sinks_until = world.time + time

/obj/item/weapon/proc/IsSinking()
    return vented_by || world.time < sinks_until

// What the panel shows. Not 0 before the gun can be used again.
/obj/item/weapon/proc/HeatShown()
    if(!IsSinking())
        return heat
    var/share = vented_by ? vented_by.work_left : (sinks_until - world.time) / sink_time
    return max(1, round(sinks_from * share, 1))

// The hotter the gun, the louder.
/obj/item/weapon/proc/LetOffSteam(mob/player/user, sound_name, amount)
    CombatSound(user, sound_name, round(STEAM_QUIETEST + (STEAM_LOUDEST - STEAM_QUIETEST) * min(1, amount / max_heat), 1))

// Degrees to either side for the next shot.
/obj/item/weapon/proc/SpreadNow(mob/player/shooter)
    . = spread + spread_bloom * bloom + SPREAD_SUPPRESSED * shooter.suppression / 100
    if(world.time < shooter.next_move_time + 2)
        . += SPREAD_MOVING
    if(shooter.IsBlind())
        . += SPREAD_BLIND

/mob/player
    // Percent of the shots that are a guaranteed hit. BASE_PRECISION is someone without
    // training (Serijas). Nothing trains it yet, so it is not saved.
    var/precision = BASE_PRECISION
    // How far moving and being under fire have sunk it, from 0 to 100 percent.
    var/tmp/moving_strain = 0
    var/tmp/fire_strain = 0

// Called by CombatTick().
/mob/player/proc/SteadyAim()
    moving_strain = NextStrain(moving_strain, world.time < next_move_time + 2 ? 100 : 0)
    // SUPPRESSION_REST after the last shot nearby they are not under fire any more, even if
    // the suppression itself takes longer to fade.
    fire_strain = NextStrain(fire_strain, world.time < suppressed_until ? round(suppression, 1) : 0)

/proc/NextStrain(strain, goal)
    if(strain < goal)
        return min(goal, strain + PRECISION_SINKS * COMBAT_TICK / 10)
    return max(goal, strain - PRECISION_CLIMBS * COMBAT_TICK / 10)

// The Precision for a shot right now, at this person if there is one.
/mob/player/proc/PrecisionNow(mob/player/goal)
    var/lost = round(MOVING_COSTS * moving_strain / 100, 1) + round(UNDER_FIRE_COSTS * fire_strain / 100, 1)
    lost += round(STRESS_COSTS * max(0, stress - STRESS_SHAKES_FROM) / (100 - STRESS_SHAKES_FROM), 1)
    . = max(min(precision, LOWEST_PRECISION), precision - lost)
    if(goal)
        var/static/list/closer = CLOSE_PRECISION
        var/distance = max(1, get_dist(src, goal))
        if(distance <= closer.len)
            . = min(100, . + closer[distance])

/mob/player/proc/RollAccuracy()
    return rand(1, 100)

// For a shot that is neither safe nor critical. 1 if it still hits.
/mob/player/proc/FlipCoin()
    return prob(50)

// The damage of the next shot is multiplied by this. 0 is a miss.
/mob/player/proc/ShotFactor(mob/player/goal)
    var/accuracy = RollAccuracy()
    if(accuracy > CRIT_ABOVE)
        return CRIT_FACTOR
    if(accuracy <= PrecisionNow(goal))
        return 1
    if(!FlipCoin())
        return 0
    if((ALWAYS_REROLL_GRAZES || moving_strain || fire_strain) && !FlipCoin())
        return 0
    return GRAZE_FACTOR

/mob/player
    // The last person TellShot() told of, and what = when it may tell that again.
    var/tmp/mob/player/last_told
    var/tmp/list/next_told = list()

// Misses, half hits and critical hits (Serijas), but no normal ones. Names are only for
// those who see the person.
/mob/player/proc/TellShot(mob/player/victim, factor)
    if(factor == 1)
        return
    if(victim != last_told)
        last_told = victim
        next_told = list()
    var/what = !factor ? "misses" : factor < 1 ? "grazes" : "hits"
    if(what != "hits" && world.time < next_told[what])
        return
    next_told[what] = world.time + SHOT_MESSAGE_PAUSE
    var/ending = what == "hits" ? " critically!" : "."
    ChatLine("Your shot [what] [victim.NameMarkup()][ending]")
    if(!victim.IsDead())
        victim.ChatLine("[victim.CanSee(src) ? "[NameMarkup("'s")]" : "A"] shot [what] you[ending]")
    for(var/mob/player/watcher in viewers(src))
        if(watcher != src && watcher != victim && watcher.CanSee(src) && watcher.CanSee(victim))
            watcher.ChatLine("[NameMarkup("'s")] shot [what] [victim.NameMarkup()][ending]")

// Returns 1 if a shot was fired. The number is that of the shot in a burst.
/obj/item/weapon/proc/Fire(mob/player/shooter, mob/player/goal, number = 1)
    if((number == 1 && world.time < next_shot) || is_wrecked || world.time < overheated_until || shooter.work || !shooter.CanAct() || !shooter.CanLift(src))
        return 0
    // Not at a person: the shot lands where the reticle is.
    var/list/aim = goal ? null : shooter.AimedPlace()
    var/list/shot = aim ? shooter.ChooseShot(aim[4], aim[5]) : shooter.AimShot(goal)
    if(!shot)
        if(world.time >= shooter.next_wall_message)
            shooter.next_wall_message = world.time + 30
            shooter.ChatLine("There is only a wall in front of you.")
        return 0
    Cool()
    if(number == 1)
        next_shot = world.time + fire_delay
    // Dug in, nobody turns around to look.
    shooter.FaceAngle(shot[1])
    shooter.AimHeldGun()
    var/factor = shooter.ShotFactor(goal)
    if(shooter.client)
        shooter.client.SnapReticle(goal, factor)
        if(goal)
            shooter.client.MarkTarget(goal, shooter.aim_zone, fire_delay, factor)
    // Degrees a miss passes beside the person, to one of the sides.
    var/side = pick(-1, 1)
    var/beside = 0
    if(!factor && goal)
        beside = arctan(max(shot[4], 32), rand(MISS_NEAREST, min(MISS_FARTHEST, MISS_NEAREST + round(shot[4] / 8, 1))))
    // Rather where no wall is in the way.
    if(beside && shooter.WayBlocked(shot[2], shot[3], shot[1] + side * beside, shot[4]) > shooter.WayBlocked(shot[2], shot[3], shot[1] - side * beside, shot[4]))
        side = -side
    var/wide = SpreadNow(shooter)
    CombatSound(shooter, sound_name, sound_volume, reach = sound_reach)
    hits = list()
    shield_spots = list()
    has_sizzled = 0
    for(var/i in 1 to pellets)
        // Shots near the middle are more likely. At a person, the first one flies straight.
        var/off = goal && i == 1 ? 0 : (rand() + rand() - 1) * wide
        if(beside)
            // Away from the person, so no pellet seems to go through them.
            off = side * (beside + abs(off))
        // As far off lengthwise as to the sides.
        var/list/land = aim ? Scatter(aim, shot[2], shot[3], off, (rand() + rand() - 1) * wide) : null
        TraceShot(shooter, shot[2], shot[3], shot[1] + off, goal, factor, land)
    if(!factor && goal)
        shooter.TellShot(goal, factor)
    // All pellets together are one hit, see Health.dm. They are rounded together, too.
    var/list/all_hits = hits
    var/list/all_spots = shield_spots
    for(var/mob/player/victim in all_hits)
        shooter.TellShot(victim, factor)
        // Before the damage, so whoever goes down does it where they land.
        var/is_blasted = throws_back && factor >= 1 && victim.ThrowBack(shooter)
        if(victim.TakeDamage(round(all_hits[victim] * factor, 1), ARMOR_SHARE, shooter.aim_zone, destroys, round(all_hits[victim] / damage, 1), all_spots[victim], factor > 1))
            victim.SplatterBehind(shooter, factor > 1)
        if(is_blasted && factor > 1)
            victim.ThrowDown()
    if(!shooter)
        return 1
    bloom = min(1, bloom + bloom_shot)
    // A burst has it after its last shot, see FireBurst().
    if(burst == 1)
        AfterFire(shooter)
    return 1

// The heat and the recoil of one pull of the trigger.
/obj/item/weapon/proc/AfterFire(mob/player/shooter)
    Cool()
    var/is_protected = IsProtected()
    if(is_protected)
        clip.TakeHeat(heat)
    heat = min(max_heat, heat + shot_heat)
    if(heat >= max_heat)
        if(is_protected)
            // Also if this very shot has filled the clip: that is the last time it helps.
            Vent()
            overheated_until = world.time + OVERHEAT_PAUSE
            SinkHeat(max_heat, OVERHEAT_PAUSE)
            TellCooling(shooter)
            // The Mantis does that after every shot, so there only the sounds tell of it.
            if(shot_heat < max_heat)
                shooter.ChatLine("<b>Your [html_encode(NameInText())] locks, and its thermal clip takes the heat.</b>")
        else
            Detonate(shooter)
    if(is_protected && clip.is_overheated)
        // Ends the burst, so nobody goes on without knowing it.
        shooter.trigger_held = 0
        shooter.ChatLine("<b>Your thermal clip is overheated and takes no more heat. Eject it with Ctrl+R.</b>")
    if(shooter.client)
        shooter.client.UpdateReticle()
        shooter.client.Kick(shooter.dir, recoil)

// A locked gun steams for 3 seconds. Then two struck notes, C# and F#, tell that it can fire
// again (Serijas), but only if it is still in the hand. The F# begins at that moment.
#define READY_TIME 5
/obj/item/weapon/proc/TellCooling(mob/player/shooter)
    spawn(steam_waits)
        if(shooter && shooter.weapon == src)
            LetOffSteam(shooter, "steam", max_heat)
    spawn(OVERHEAT_PAUSE - READY_TIME)
        if(shooter && shooter.weapon == src && shooter.HoldsGun() && !is_wrecked)
            CombatSound(shooter, "ready", 35)

// ---- Thrown back by a shotgun

/mob/player
    // Until then the mouse does not turn this character.
    var/tmp/thrown_until = 0

// By a blast from close by. Returns 1 if it was close enough, also if there is no room.
/mob/player/proc/ThrowBack(mob/player/shooter)
    var/distance = get_dist(shooter, src)
    if(distance < 1 || distance > BLAST_REACH)
        return 0
    var/away = AngleTo(x - shooter.x, y - shooter.y)
    // Ends a burst, which would turn them back at once.
    trigger_held = 0
    thrown_until = world.time + THROW_TURNS
    LeaveCover()
    var/turf/goal = ThrowGoal(turn(NORTH, -45 * round(away / 45, 1)))
    if(goal)
        if(client && client.context_entries)
            client.CloseContextMenu()
        var/turf/start = loc
        glide_size = world.icon_size * world.tick_lag / THROW_TIME
        if(client)
            client.glide_size = glide_size
        // Not Move(), because nothing about it is a step of their own.
        loc = goal
        NoteGlide(start, THROW_TIME)
        next_move_time = max(next_move_time, world.time + THROW_TIME)
        ResetShuffle()
    if(!IsLying())
        // Any direction that does not look towards the shooter.
        var/list/directions = list()
        for(var/direction in list(NORTH, SOUTH, EAST, WEST))
            if(AngleBetween(DirectionAngle(direction), away) <= 90)
                directions += direction
        dir = pick(directions)
    SightChanged()
    return 1

// The next tile in this direction, or null if something is in the way.
/mob/player/proc/ThrowGoal(direction)
    var/turf/goal = get_step(src, direction)
    if(!SpawnIsFree(goal))
        return null
    // Diagonally, nobody flies through the corner of a wall.
    if(direction & (direction - 1))
        if(IsBlocking(get_step(src, direction & (NORTH | SOUTH))) || IsBlocking(get_step(src, direction & (EAST | WEST))))
            return null
    return goal

// They stay prone until they get up themselves.
/mob/player/proc/ThrowDown()
    if(IsDown())
        return
    var/was_flat = IsFlat()
    stance = STANCE_PRONE
    is_running = 0
    if(!was_flat)
        LieDown()
    ShowToWatchers(FormatChatAction("is thrown to the floor by the blast."), src)
    ChatLine("<b>The blast throws you to the floor.</b>")

// Into a bag, or to the floor if it is overheated or there is no room.
/obj/item/weapon/proc/EjectClip(mob/player/user)
    var/obj/item/thermal_clip/old = clip
    if(!old)
        user.ChatLine("There is no thermal clip in your [html_encode(NameInText())].")
        return
    clip = null
    // Ends the burst, because nothing protects the gun now.
    user.trigger_held = 0
    old.ShowHeat()
    CombatSound(user, "eject", 50)
    if(!old.is_overheated && user.Stow(old))
        return
    old.LandOn(user.loc, rand(-18, 18), rand(-20, 0))
    user.ChatLine(old.is_overheated ? "You drop the overheated thermal clip." : "You have no room for the thermal clip and drop it.")

/obj/item/weapon/proc/Detonate(mob/player/user)
    is_wrecked = 1
    heat = 0
    user.trigger_held = 0
    CombatSound(user, "detonation", 90)
    ShowHit(user, "detonation")
    user.ShowToWatchers("[user.NameMarkup("'s")] <b>[html_encode(NameInText())] blows up!</b>")
    for(var/mob/player/person in range(1, user))
        person.TakeDamage(person == user ? DETONATION_DAMAGE : DETONATION_NEARBY, destroys = DETONATION_DESTROYS)
        person.AddSuppression(40)

/mob/player
    // The last try to vent the gun failed, so the next one works.
    var/tmp/has_fumbled = 0

/mob/player/proc/Fumbles()
    has_fumbled = !has_fumbled && stress > FUMBLES_ABOVE && prob(FUMBLE_CHANCE)
    return has_fumbled

// With a clip in the gun it vents the gun, and without one it puts one in.
/obj/item/weapon/proc/Reload(mob/player/user)
    if(is_wrecked)
        user.ChatLine("It is wrecked. A thermal clip won't help.")
    else if(clip)
        VentByHand(user)
    else
        PutClipIn(user)

/obj/item/weapon/proc/VentByHand(mob/player/user)
    var/obj/item/thermal_clip/used = clip
    if(used.IsOverheated())
        user.ChatLine("The thermal clip is overheated. Eject it with Ctrl+R first.")
        return
    Cool()
    if(!heat)
        user.ChatLine("Your [html_encode(NameInText())] is already cool.")
        return
    // Known from the start, so a gun that keeps its heat neither hisses nor shows it sinking.
    var/had_fumbled = user.has_fumbled
    var/is_failing = user.Fumbles()
    if(!is_failing)
        sinks_from = heat
        vented_by = user
        LetOffSteam(user, "steam_fine", heat)
    if(!user.DoWork("VENTING", RELOAD_TIME, 1) || user.weapon != src || clip != used)
        // That try did not count.
        if(user)
            user.has_fumbled = had_fumbled
        // What is gone from the bar is in the clip.
        var/gone = is_failing ? 0 : max(0, heat - HeatShown())
        vented_by = null
        if(gone && used)
            used.TakeHeat(gone)
            heat -= gone
        return
    vented_by = null
    if(is_failing)
        user.ChatLine("You fumble to discharge your thermal clip.")
        return
    Vent()
    CombatSound(user, "insert", 50)
    if(used.is_overheated)
        user.ChatLine("<b>Your thermal clip is overheated and takes no more heat. Eject it with Ctrl+R.</b>")

/obj/item/weapon/proc/PutClipIn(mob/player/user)
    var/list/clips = user.UsableClips()
    if(!clips.len)
        user.ChatLine("You have no thermal clip that a gun can use.")
        return
    if(!user.DoWork("RELOADING", RELOAD_TIME, 1, user.CoolestClip()) || user.weapon != src || clip)
        return
    // Again, because the first one can be gone.
    var/obj/item/thermal_clip/best = user.CoolestClip()
    if(!best)
        return
    clip = best
    clip.loc = src
    clip.pixel_x = 0
    clip.pixel_y = 0
    CombatSound(user, "insert", 50)

/mob/player/verb/Reload()
    set name = "Reload"
    set category = "Combat"
    // While something is dragged, R turns it.
    if(client && client.TurnLifted())
        return
    if(!weapon || !CanAct() || work || !CheckHand())
        return
    // A holstered gun stays where it is.
    weapon.Reload(src)

// At any time, also while the gun is locked.
/mob/player/verb/EjectClip()
    set name = "Eject Clip"
    set category = "Combat"
    if(weapon && CanAct() && CheckHand())
        weapon.EjectClip(src)

/mob/player/verb/DrawWeapon()
    set name = "Draw or Holster"
    set category = "Combat"
    if(is_drawn)
        HolsterGun()
    else
        DrawGun(weapon)

// Only this, with H, 1, 2 or the menu of the panel, ever takes a gun in the hand. Picking one
// up or putting it into a slot leaves it holstered, so no click fires it by accident.
/mob/player/proc/DrawGun(obj/item/weapon/gun)
    if(!gun || !CanAct() || work)
        return
    if(!CanLift(gun))
        ChatLine("You can't lift your [html_encode(gun.NameInText())] with an arm like this.")
        return
    trigger_held = 0
    is_drawn = 0
    weapon = gun
    ShowToWatchers(FormatChatAction("draws [gun.WithArticle()]."))
    // Meanwhile it can be dropped, taken off or gone.
    if(HandleGun("DRAWING", gun.draw_sound || "draw_[gun.sound_name]", gun.draw_time) && gun && weapon == gun)
        is_drawn = 1
    GunHandled()

/mob/player/proc/HolsterGun()
    if(!weapon || !CanAct() || work)
        return
    // It can't fire from the first moment on.
    trigger_held = 0
    is_drawn = 0
    ShowToWatchers(FormatChatAction("holsters [weapon.WithArticle()]."))
    HandleGun("HOLSTERING", "holster", HOLSTER_TIME)
    GunHandled()

// Takes longer under fire. Returns 1 if nothing interrupted it.
/mob/player/proc/HandleGun(label, sound_name, normal_time)
    var/time = -round(-normal_time * SlowFactor())
    work = label
    if(client)
        client.MoveReticle(label == "DRAWING", time)
        client.SendVitals()
    var/end = world.time + time
    var/has_sounded = 0
    while(world.time < end && CanAct())
        // So the sound always ends when the gun is ready.
        if(!has_sounded && end - world.time <= normal_time)
            has_sounded = 1
            CombatSound(src, sound_name, sound_name == "holster" ? 30 : 50)
        sleep(world.tick_lag)
    work = null
    return CanAct()

/mob/player/proc/GunHandled()
    if(!client)
        return
    client.EndReticleMove()
    client.CheckAimApart()
    client.SendVitals()
    client.SendGear()

// ---- Angles are clockwise from north, as in DirectionAngle()

/proc/AngleTo(across, up)
    if(!across && !up)
        return 0
    return (450 - arctan(across, up)) %% 360

// From 0 to 180.
/proc/AngleBetween(first, second)
    var/difference = abs(first - second) % 360
    return difference > 180 ? 360 - difference : difference

/proc/AngleDirection(angle)
    switch(round((angle % 360 + 360) % 360 / 90, 1))
        if(1)
            return EAST
        if(2)
            return SOUTH
        if(3)
            return WEST
    return NORTH

/mob/player
    // The gun is in the hand and not holstered.
    var/tmp/is_drawn = 0
    var/tmp/trigger_held = 0
    var/tmp/is_firing = 0
    // Where the mouse is, seen from the character.
    var/tmp/aim_angle = 0
    var/tmp/next_wall_message = 0
    // Where the gun was held for the last shot, in pixels from the middle of the tile.
    // HeldGun.dm shows it.
    var/tmp/lean_x = 0
    var/tmp/lean_y = 0

/mob/player/proc/HoldsGun()
    return weapon && is_drawn && CanAct() && CanLift(weapon)

/mob/player/proc/FaceAngle(angle)
    var/direction = AngleDirection(angle)
    if(IsDugIn() || direction == dir)
        return
    dir = direction
    SightChanged()

// ---- The path of a shot

// The middle of the body on the map in pixels, where shots can hit it.
/mob/player/proc/BodyPlace()
    var/size = world.icon_size
    var/place_x = (x - 0.5) * size
    var/place_y = (y - 0.5) * size
    if(is_peeking && peek_side)
        // Leaning around the corner of a wall.
        place_x += peek_side == EAST ? CORNER_LEAN : peek_side == WEST ? -CORNER_LEAN : 0
        place_y += peek_side == NORTH ? CORNER_LEAN : peek_side == SOUTH ? -CORNER_LEAN : 0
    return list(place_x, place_y)

// ---- How high shots fly. This is only what it looks like: what they hit follows from the
// lines on the floor and from aim_zone.

// Zone = lowest and highest place of its shots, in percent of BODY_HEIGHT from the feet.
// Serijas: legs up to 30, arms and stomach 31 to 60, chest 64 to 74, where it is drawn,
// head up to 90 and nothing above, or shots would only scrape the top of the head. Within
// that, the numbers are as close to the bodies in Bodies.dmi as they can be.
/proc/ShotHeights()
    var/static/list/heights = list(
        "head" = list(80, 90),
        "torso" = list(64, 74),
        "stomach" = list(47, 54),
        "left_arm" = list(45, 60),
        "right_arm" = list(45, 60),
        "left_leg" = list(25, 30),
        "right_leg" = list(25, 30))
    return heights

// In pixels above the middle of the tile, like GUN_HEIGHT.
/proc/PercentHeight(percent)
    return round(BODY_HEIGHT * percent / 100, 1) - world.icon_size / 2

// A little different for every shot.
/mob/player/proc/ShotHeight()
    var/list/heights = ShotHeights()
    var/list/range = heights[aim_zone]
    return PercentHeight(rand(range[1], range[2]))

// The middle of them, for aiming with the mouse.
/mob/player/proc/AimHeight()
    var/list/heights = ShotHeights()
    var/list/range = heights[aim_zone]
    return PercentHeight((range[1] + range[2]) / 2)

// How far beside the middle of the body shots at arms and legs land, in pixels. Serijas:
// half of the way from the middle of the tile to its edge, and 9 for the legs, which are
// drawn closer to the middle.
#define ARM_ASIDE 16
#define LEG_ASIDE 9
// Krogans are larger (Serijas), and the arms of these others are farther out than 16 too.
/proc/ArmAside(race)
    var/static/list/farther = list("Krogan" = 26, "Turian" = 19, "Quarian" = 18)
    return farther[race] || ARM_ASIDE

// Pixels to the right on the screen. Left and right are those of the target (Serijas), so
// the left arm is on the right of someone who looks at the viewer, and on the left of
// someone who shows their back. From the side, BodyParts.dm knows where they are.
/mob/player/proc/HitAside(zone, height)
    if(dir != NORTH && dir != SOUTH)
        return findtext(zone, "_") ? SideAside(icon_state, dir, zone, height + world.icon_size / 2, body_width) : 0
    var/static/list/sides = list("left_arm" = ARM_ASIDE, "right_arm" = -ARM_ASIDE, "left_leg" = LEG_ASIDE, "right_leg" = -LEG_ASIDE)
    var/aside = sides[zone] || 0
    if(findtext(zone, "_arm"))
        aside = aside > 0 ? ArmAside(race) : -ArmAside(race)
    return (dir == NORTH ? -1 : 1) * aside

// Where a shot of this height at this zone shows on this body: list(x, y) in pixels from
// BodyPlace(). The height is the one on a body of normal height. On someone who lies, the
// same part of the body is somewhere else.
/mob/player/proc/HitSpot(height, zone)
    var/aside = HitAside(zone, height)
    height = HeightOnBody(height)
    if(!IsFlat())
        return list(aside, height)
    // LyingShape() moves the picture around its middle.
    var/matrix/shape = LyingShape()
    var/half_tile = world.icon_size / 2
    var/up = height + half_tile - BODY_HEIGHT / 2
    return list(round(shape.a * aside + shape.b * up + shape.c, 1), round(shape.d * aside + shape.e * up + shape.f, 1) + BODY_HEIGHT / 2 - half_tile)

// Around the end of a wall, while peeking or shooting blind.
/mob/player/proc/LeansAround()
    return cover_dir && IsWall(cover_thing) && (is_peeking || IsBlind())

// Every place the muzzle can reach, in pixels from the middle of the tile. The most
// relaxed one comes first. Empty if there is only a wall.
/mob/player/proc/MuzzlePlaces(angle)
    if(LeansAround())
        var/side = is_peeking ? peek_side : CornerSide()
        if(!side)
            return list()
        // Out beside the wall, and up to its far half to get around it further.
        . = list()
        for(var/ahead in list(0, CORNER_AHEAD / 2, CORNER_AHEAD))
            . += list(list(
                (side == EAST) * CORNER_REACH - (side == WEST) * CORNER_REACH + (cover_dir == EAST) * ahead - (cover_dir == WEST) * ahead,
                (side == NORTH) * CORNER_REACH - (side == SOUTH) * CORNER_REACH + (cover_dir == NORTH) * ahead - (cover_dir == SOUTH) * ahead))
        return
    . = list(list(0, 0))
    // Leaning to the left and right, past whatever is in the way.
    for(var/aside in list(LEAN_REACH / 2, -LEAN_REACH / 2, LEAN_REACH, -LEAN_REACH))
        . += list(list(cos(angle) * aside, -sin(angle) * aside))

// The best way to hit this place: list(angle, x, y, distance) with the muzzle on the map
// in pixels, or null if there is only a wall. A shot does not start where the character
// stands when the gun is held around a corner.
/mob/player/proc/ChooseShot(place_x, place_y, is_person)
    var/size = world.icon_size
    var/middle_x = (x - 0.5) * size
    var/middle_y = (y - 0.5) * size
    var/across = place_x - middle_x
    var/up = place_y - middle_y
    var/distance = sqrt(across ** 2 + up ** 2)
    // Between the character and the muzzle, the shot would go backwards.
    if(!is_person && distance && distance < AIM_NEAR)
        across *= AIM_NEAR / distance
        up *= AIM_NEAR / distance
    var/list/best
    var/least = 0
    var/list/best_spot
    for(var/list/spot in MuzzlePlaces(AngleTo(across, up)))
        var/way_x = across - spot[1]
        var/way_y = up - spot[2]
        var/angle = AngleTo(way_x, way_y)
        var/length = sqrt(way_x ** 2 + way_y ** 2)
        var/muzzle_x = middle_x + spot[1]
        var/muzzle_y = middle_y + spot[2]
        // The line itself counts most, but a shot needs a little room beside it.
        var/blocked = WayBlocked(muzzle_x, muzzle_y, angle, length) * 4
        blocked += WayBlocked(muzzle_x, muzzle_y, angle - AIM_ROOM, length) + WayBlocked(muzzle_x, muzzle_y, angle + AIM_ROOM, length)
        if(!best || blocked < least - 16)
            best = list(angle, muzzle_x, muzzle_y, length)
            best_spot = spot
            least = blocked
        if(!least)
            break
    if(!best)
        return null
    lean_x = best_spot[1]
    lean_y = best_spot[2]
    best[1] = PastCorner(best[1])
    return best

// How many pixels of the way are behind something that stops every shot.
/mob/player/proc/WayBlocked(from_x, from_y, angle, length)
    var/size = world.icon_size
    var/turf/last_tile = loc
    for(var/way = 0, way <= length, way += 8)
        var/turf/tile = locate(round((from_x + sin(angle) * way) / size) + 1, round((from_y + cos(angle) * way) / size) + 1, z)
        if(!tile)
            return length - way
        if(tile == last_tile)
            continue
        last_tile = tile
        if(IsBlocking(tile))
            return length - way
    return 0

// Something that is no cover at all, or a wall. Returns it, or null.
/proc/IsBlocking(turf/tile)
    if(tile.density)
        return tile
    for(var/obj/thing in tile)
        if(thing.density && (!thing.cover_value || IsWall(thing)))
            return thing
    return null

// Still behind the corner one leans at, the shot passes the wall instead of hitting it.
/mob/player/proc/PastCorner(angle)
    if(!LeansAround())
        return angle
    var/side = is_peeking ? peek_side : CornerSide()
    if(!side)
        return angle
    var/ahead = DirectionAngle(cover_dir)
    // 1 if the corner is clockwise from the wall.
    var/turned = side == turn(cover_dir, -90) ? 1 : -1
    // Positive away from the wall, from -180 to 180.
    var/outward = ((angle - ahead) * turned + 540) %% 360 - 180
    // The longer the wall goes on ahead, the closer the shot stays to its side.
    var/length = world.icon_size / 2 - ((cover_dir & (NORTH | SOUTH)) ? abs(lean_y) : abs(lean_x))
    var/turf/tile = cover_thing
    for(var/i in 1 to 8)
        if(!tile || !tile.density)
            break
        length += world.icon_size
        tile = get_step(tile, cover_dir)
    var/limit = arctan(length, CORNER_REACH - world.icon_size / 2 - 4)
    if(outward < -limit && outward > -60)
        return (ahead - limit * turned + 360) %% 360
    return angle

// What ends a shot on this tile, or null. Low cover only does it sometimes, by its value,
// but always when it was aimed at.
/obj/item/weapon/proc/StopsShot(turf/tile, mob/player/shooter, is_close, atom/aimed)
    var/atom/blocking = IsBlocking(tile)
    if(blocking)
        return blocking
    for(var/obj/thing in tile)
        if(!thing.density)
            continue
        if(thing == aimed)
            return thing
        // Everyone shoots over the cover right in front of them.
        if(!is_close && thing != shooter.cover_thing && prob(thing.cover_value / 2))
            return thing
    return null

// The factor is that of ShotFactor(). A miss flies past everyone, but walls and cover stop it, and it suppresses
// like any other shot. Without a person as the goal, `land` from Scatter() is the place where
// it is meant to land, and on the floor it ends there.
/obj/item/weapon/proc/TraceShot(mob/player/shooter, from_x, from_y, angle, mob/player/goal, factor = 1, list/land)
    var/size = world.icon_size
    var/step_x = sin(angle)
    var/step_y = cos(angle)
    // First as far as the shot can fly at all.
    var/atom/aimed = land ? land[3] : null
    var/is_at_floor = isturf(aimed) && !aimed.density
    var/length = is_at_floor ? sqrt((land[1] - from_x) ** 2 + (land[2] - from_y) ** 2) : max(SHOT_REACH, view_reach * 100)
    // The wall or thing it lands in, and the tile in front of that.
    var/atom/struck
    var/turf/tile_before
    var/turf/last_tile = shooter.loc
    for(var/way = 0, way <= length, way += 8)
        var/turf/tile = locate(round((from_x + step_x * way) / size) + 1, round((from_y + step_y * way) / size) + 1, shooter.z)
        if(!tile)
            length = way
            break
        if(tile == last_tile)
            continue
        tile_before = last_tile
        last_tile = tile
        struck = StopsShot(tile, shooter, way < size * 1.5, aimed)
        if(struck)
            length = way
            break
    // Then the first person in the way. Everyone in reach is measured only once.
    var/mob/player/victim
    var/list/ways = list()
    var/list/misses = list()
    for(var/mob/player/person in range(SIGHT_RANGE, shooter))
        if(person == shooter || person.is_ghosting)
            continue
        var/list/place = person.BodyPlace()
        var/across = place[1] - from_x
        var/up = place[2] - from_y
        var/way = across * step_x + up * step_y
        ways[person] = way
        misses[person] = abs(across * step_y - up * step_x)
        // Someone on the floor is only hit on purpose.
        if(!factor || way <= 0 || way >= length || misses[person] > BODY_RADIUS || (person.IsDown() && person != goal))
            continue
        length = way
        victim = person
    // Their cover takes it.
    if(victim && victim.CoversAgainst(from_x, from_y))
        length = max(0, length - size / 2)
        struck = victim.cover_thing
        tile_before = victim.loc
        victim = null
        land = null
    for(var/mob/player/person in ways)
        // A miss is close enough for whoever it was meant for, also when it ends in a wall
        // beside them.
        if(person.IsDown() || ways[person] < 0 || (ways[person] > length + size && !(!factor && person == goal)))
            continue
        var/miss = misses[person]
        if(miss < NEAR_MISS)
            person.AddSuppression(suppressing * (1 - miss / NEAR_MISS / 2))
    var/end_x = from_x + step_x * length
    var/end_y = from_y + step_y * length
    // Always one straight line from the gun to where it ends (Serijas), at the height of the
    // part that was aimed at.
    var/height = shooter.ShotHeight()
    // It leaves the muzzle of the gun in the hands (Serijas).
    var/list/muzzle = shooter.MuzzlePlace()
    var/start_x = muzzle[1]
    var/start_y = muzzle[2]
    var/list/spot = list(0, height)
    if(victim)
        // The line ends where ShowHit() puts the picture of the hit.
        spot = victim.HitSpot(height, shooter.aim_zone)
        var/list/body = victim.BodyPlace()
        end_x = body[1]
        end_y = body[2]
    // The line ends exactly in the hole.
    var/list/landing
    if(!victim)
        landing = land ? LandingSpot(land, struck, shooter) : null
        if(!landing && struck)
            landing = HoleSpot(struck, tile_before, end_x, end_y, height)
    if(landing)
        end_x = landing[2]
        end_y = landing[3]
        spot = list(0, 0)
    var/barrel = DirectionAngle(shooter.held_dir) + shooter.held_angle
    ShowFlash(shooter, barrel)
    // Right in front of the shooter it already ends beside the barrel, and a line would go back.
    if((end_x + spot[1] - start_x) * sin(barrel) + (end_y + spot[2] - start_y) * cos(barrel) > 0)
        ShowTracer(shooter.z, start_x, start_y, end_x + spot[1], end_y + spot[2])
    if(victim)
        if(victim.worn_shield && victim.worn_shield.charge > 0)
            // The barrier shows and sounds all pellets together, when it takes the damage.
            if(!shield_spots[victim])
                shield_spots[victim] = list()
            shield_spots[victim] += list(victim.ShieldSpot(spot))
        else
            // A critical hit is louder and its picture larger, half a hit is quieter.
            CombatSound(victim, "flesh", factor > 1 ? 80 : factor < 1 ? 30 : 45)
            var/obj/effect/shot/mark = ShowHit(victim, "blood", spot)
            if(mark && factor > 1)
                mark.icon_state = "hit_large[rand(1, 4)]"
        hits[victim] += damage
        if(factor >= 1)
            SoundImpact(shooter, victim)
    else if(landing)
        BurnHole(landing[1], end_x, end_y, pellets > 1)
        if(!has_sizzled)
            has_sizzled = 1
            CombatSound(landing[1], "impact", 30)
            SoundImpact(shooter, landing[1])

// A moment after the shot, later the farther it flies, or its blast would cover the hit.
/obj/item/weapon/proc/SoundImpact(mob/player/shooter, atom/struck)
    if(!impact_sound)
        return
    var/turf/place = TurfOf(struck)
    var/name_now = impact_sound
    var/reach_now = sound_reach
    spawn(1 + round(get_dist(shooter, place) / 8, 1))
        CombatSound(place, name_now, 100, reach = reach_now)

// ---- What it looks like. CombatEffects.dmi holds the pictures, 64 x 64.

/obj/effect/shot
    name = "shot"
    icon = 'CombatEffects.dmi'
    mouse_opacity = 0
    plane = EFFECTS_PLANE
    layer = 90

/proc/PlaceShot(map_z, place_x, place_y, state, time = 3)
    var/size = world.icon_size
    var/turf/tile = locate(round(place_x / size) + 1, round(place_y / size) + 1, map_z)
    if(!tile)
        return null
    var/obj/effect/shot/shot = new(tile)
    shot.icon_state = state
    shot.pixel_x = round(place_x - (tile.x - 0.5) * size)
    shot.pixel_y = round(place_y - (tile.y - 0.5) * size)
    animate(shot, alpha = 0, time = time)
    spawn(time + 1)
        del(shot)
    return shot

// It hangs on the shooter, so it stays at the muzzle while they walk.
/proc/ShowFlash(mob/player/shooter, angle)
    var/obj/effect/shot/flash = new
    flash.icon_state = "flash"
    // Like the gun, see ShowHeldGun().
    flash.appearance_flags = RESET_COLOR | (shooter.IsFlat() ? RESET_TRANSFORM : 0)
    flash.pixel_x = shooter.muzzle_x
    flash.pixel_y = shooter.muzzle_y
    flash.transform = turn(matrix(), angle - 90)
    shooter.vis_contents += flash
    shooter.ShowsOnBody(flash, 2)
    // Behind the head, like the gun.
    if(shooter.held_dir == NORTH)
        GoBehind(flash, -1)
    animate(flash, alpha = 0, time = 2)
    spawn(3)
        if(flash)
            del(flash)

// One picture, 64 pixels long, stretched over the whole way.
/proc/ShowTracer(map_z, from_x, from_y, end_x, end_y)
    var/length = sqrt((end_x - from_x) ** 2 + (end_y - from_y) ** 2)
    if(length < 16)
        return
    var/obj/effect/shot/tracer = PlaceShot(map_z, (from_x + end_x) / 2, (from_y + end_y) / 2, "tracer", 2)
    if(tracer)
        var/matrix/shape = matrix()
        shape.Scale(length / world.icon_size, 1)
        shape.Turn(AngleTo(end_x - from_x, end_y - from_y) - 90)
        tracer.transform = shape

// The spot comes from HitSpot(). Without one it is the middle of the body.
/proc/ShowHit(mob/player/person, state, list/spot)
    var/list/place = person.BodyPlace()
    if(!spot)
        spot = list(0, GUN_HEIGHT)
    var/obj/effect/shot/mark = PlaceShot(person.z, place[1] + spot[1], place[2] + spot[2], state, 4)
    person.ShowsOnBody(mark, 4)
    if(mark && state == "blood")
        mark.icon = 'Blood.dmi'
        mark.icon_state = "hit[rand(1, 4)]"
        mark.color = BloodColor(person.race)
    return mark

// ---- The mouse

/client
    // Pixels on the map view, from its lower left corner, or null before the first move.
    // While the radial menu holds the aim they stay as they are, and afterwards they can be apart
    // from the real mouse for a while, see AimHold.dm.
    var/tmp/mouse_x
    var/tmp/mouse_y
    var/tmp/peek_press_time = 0
    // Set by pressing a button, until the mouse moves without one.
    var/tmp/is_button_held = 0

/client/MouseMove(object, location, control, params)
    ..()
    is_button_held = 0
    ForgetLifted()
    NoteMouse(params)

// Comes instead of MouseMove() when something else is below the mouse.
/client/MouseEntered(object, location, control, params)
    ..()
    is_button_held = 0
    ForgetLifted()
    NoteMouse(params)

// Replaces MouseMove() while a button is held.
/client/MouseDrag(src_object, over_object, src_location, over_location, src_control, over_control, params)
    ..()
    NoteMouse(params)

// Also comes when the mouse only goes on to something else on the map.
/client/MouseExited(object, location, control, params)
    ..()
    hand_left = world.time

/client/proc/NoteMouse(params)
    if(!istype(mob, /mob/player))
        return
    var/list/mouse = params2list(params)
    var/list/axes = splittext("[mouse["screen-loc"]]", ",")
    if(axes.len != 2)
        return
    var/list/x_parts = splittext(axes[1], ":")
    var/list/y_parts = splittext(axes[2], ":")
    if(x_parts.len != 2 || y_parts.len != 2)
        return
    var/from_x = hand_x
    var/from_y = hand_y
    // The way over a panel does not count, or the aim would jump.
    if(IsHandAway())
        is_aim_anchored = 0
    hand_left = null
    hand_x = (text2num(x_parts[1]) - 1) * world.icon_size + text2num(x_parts[2])
    hand_y = (text2num(y_parts[1]) - 1) * world.icon_size + text2num(y_parts[2])
    NoteRadialKey(!!mouse["shift"])
    if(is_aim_held)
        return
    if(is_aim_apart)
        FollowHand(from_x, from_y)
    else
        AimAtHand()

// The place on the map that the hand aims at in pixels, or null. That is below the real mouse,
// unless the radial menu has put the aim somewhere else. MousePlace() in PointerSway.dm is the one
// below the reticle, with its sway.
/client/proc/HandPlace()
    var/list/camera = bounds
    if(isnull(mouse_x) || !camera || camera.len < 2)
        return null
    return list(camera[1] - 1 + mouse_x, camera[2] - 1 + mouse_y)

// Again after every step, because the map moves below the mouse.
/mob/player/proc/UpdateAim()
    var/list/place = client ? client.MousePlace() : null
    if(!place || !isturf(loc))
        ShowHeldGun()
        return
    var/size = world.icon_size
    aim_angle = AngleTo(place[1] - (x - 0.5) * size, place[2] - (y - 0.5) * size - HeightOnBody(GUN_HEIGHT))
    // Not at every wobble around a diagonal.
    if(is_peeking && AngleBetween(aim_angle, DirectionAngle(dir)) > 55)
        FaceAngle(aim_angle)
    KeepCornerSide()
    ShowHeldGun()

// The person below the mouse, as the player sees it. Bodies are taller than their tile, so
// aiming at a head would miss without this. The dead can be shot, too (Serijas), but whoever
// is alive comes before a body on the floor.
/mob/player/proc/PersonBelowMouse()
    if(!MouseOnMap())
        return null
    var/mob/player/best
    var/best_rank = 0
    for(var/mob/player/person in range(SIGHT_RANGE, src))
        if(person == src || person.is_ghosting || !CanSee(person))
            continue
        var/list/beside = MouseBeside(person)
        var/across = beside[1]
        var/up = beside[2]
        // On the drawn body itself, see BodyParts.dm.
        var/is_drawn_here = !!person.PartAt(across, up, 1)
        if(!is_drawn_here && !person.IsNear(across, up) && !person.PartAt(across, up))
            continue
        // A drawn body wins over the space beside one. Whoever stands further south is in front.
        var/rank = (person.IsDead() ? 0 : 2) + is_drawn_here
        if(!best || rank > best_rank || (rank == best_rank && person.y < best.y))
            best = person
            best_rank = rank
    return best

// Is this place close enough to the body for a shot at it?
/mob/player/proc/IsNear(across, up)
    if(!IsFlat())
        return abs(across) <= 26 && up >= 0 && up <= 112
    if(dir == NORTH || dir == SOUTH)
        return abs(across) <= 26 && up >= -22 && up <= 86
    return abs(across) <= 56 && up >= 0 && up <= 48

// What the player literally aims at, if it is not a person: list(x, y, thing, ground x,
// ground y) in pixels on the map. The first two are the place below the reticle, the last two
// where on the floor the shot has to fly to get there. Null for blind shots around cover,
// without a player, and for the void: those only go by the direction.
/mob/player/proc/AimedPlace()
    var/list/place = client && !IsBlind() ? client.MousePlace() : null
    if(!place)
        return null
    var/atom/thing = ThingDrawnAt(place[1], place[2], z)
    if(!thing || !thing.HoleArea())
        return null
    . = list(place[1], place[2], thing, place[1], place[2])
    var/turf/tile = TurfOf(thing)
    if(thing == tile && !tile.density)
        return
    // Something solid: towards the side of it that is open to the shooter, or the shot would
    // end early in the wall beside it.
    var/size = world.icon_size
    var/left = (tile.x - 1) * size
    var/low = (tile.y - 1) * size
    .[4] = max(left + 2, min(left + size - 2, place[1]))
    .[5] = max(low + 2, min(low + size - 2, place[2]))
    var/turf/beside = tile.x == x ? null : get_step(tile, x > tile.x ? EAST : WEST)
    var/turf/ahead = tile.y == y ? null : get_step(tile, y > tile.y ? NORTH : SOUTH)
    var/is_open_beside = beside && !IsBlocking(beside)
    var/is_open_ahead = ahead && !IsBlocking(ahead)
    if(is_open_beside && !is_open_ahead)
        .[4] = x > tile.x ? left + size - 2 : left + 2
    else if(is_open_ahead && !is_open_beside)
        .[5] = y > tile.y ? low + size - 2 : low + 2

// The place where one shot at AimedPlace() lands, these degrees off to the side and
// lengthwise: list(x, y, thing that was aimed at).
/proc/Scatter(list/aim, from_x, from_y, aside, ahead)
    var/across = aim[1] - from_x
    var/up = aim[2] - from_y
    return list(aim[1] + up * sin(aside) + across * sin(ahead), aim[2] - across * sin(aside) + up * sin(ahead), aim[3])

// At a person, at the mouse, or just ahead for whoever has no player.
/mob/player/proc/AimShot(mob/player/goal)
    if(goal)
        var/list/body = goal.BodyPlace()
        return ChooseShot(body[1], body[2], 1)
    var/list/place = client ? client.MousePlace() : null
    if(place)
        return ChooseShot(place[1], place[2] - AimHeight())
    var/size = world.icon_size
    return ChooseShot((x - 0.5 + sin(aim_angle) * 8) * size, (y - 0.5 + cos(aim_angle) * 8) * size)

/mob/player/proc/FireOnce(number = 1)
    UpdateAim()
    return weapon.Fire(src, IsBlind() ? null : PersonBelowMouse(), number)

// One pull of the trigger. Returns 1 if anything was fired.
/mob/player/proc/FireBurst()
    var/obj/item/weapon/gun = weapon
    if(!FireOnce())
        return 0
    if(!gun || gun.burst == 1)
        return 1
    for(var/i in 2 to gun.burst)
        sleep(gun.burst_delay)
        // Whoever goes down or puts it away ends the burst.
        if(!gun || weapon != gun || !HoldsGun() || !FireOnce(i))
            break
    if(gun)
        gun.AfterFire(src)
    return 1

/mob/player/proc/PullTrigger()
    trigger_held = 1
    if(is_firing)
        return
    is_firing = 1
    spawn(0)
        // On the way out of cover, the shot waits for the peek.
        for(var/i in 1 to 5)
            if(!wants_peek || is_peeking || !cover_dir)
                break
            sleep(1)
        var/wait = weapon ? weapon.next_shot - world.time : 0
        if(wait <= CLICK_KEEPS)
            while(weapon && world.time < weapon.next_shot)
                sleep(world.tick_lag)
        // Only the gun of this click, never the next one that is drawn.
        var/obj/item/weapon/gun = weapon
        while(HoldsGun() && weapon == gun)
            var/fired = FireBurst()
            // Without a usable clip it goes on, too: whoever still needs to fire is on
            // their own (Serijas).
            if(!weapon || !weapon.is_automatic || weapon.is_wrecked || !trigger_held || work)
                break
            sleep(max(world.tick_lag, fired ? weapon.fire_delay : 0))
        is_firing = 0

/client/MouseDown(object, location, control, params)
    ..()
    // While another button is held, a click can come with the place where that one was
    // pressed. MouseDrag() has the right one already.
    if(!is_button_held)
        NoteMouse(params)
    is_button_held = 1
    var/list/click = params2list(params)
    if(istype(object, /obj/context_menu) || !istype(mob, /mob/player))
        return
    if(istype(object, /obj/effect/hud/radial))
        var/obj/effect/hud/radial/part = object
        if(click["button"] != "middle")
            PressRadial(part.place, click["button"] == "left")
        return
    var/mob/player/player = mob
    // "left" and "right" are set for every button that is down. Only "button" tells
    // which one was pressed now, for example the left one while the right one peeks.
    if(click["button"] == "right")
        // While the radial menu is open, it opens the right-click menu there, too.
        player.is_peek_held = !is_aim_held
        if(player.cover_dir && !is_aim_held)
            if(player.is_peeking)
                // Second tap.
                peek_press_time = -100
                player.StopPeeking()
            else
                peek_press_time = world.time
                player.StartPeeking()
        return
    // The first click after typing only goes back to the game, and Ctrl turns.
    if(click["button"] == "left" && !click["ctrl"] && !is_typing && !context_entries)
        if(ClickItem(ThingAtAim(object)))
            return
        // The normal pointer never shoots, see AimHold.dm.
        if(is_aim_held)
            return
        if(player.HoldsGun())
            player.AimAtClickedPart()
            player.PullTrigger()
        else if(player.weapon && player.is_drawn && player.CanAct() && world.time >= player.next_wall_message)
            player.next_wall_message = world.time + 30
            player.ChatLine("You can't lift your [html_encode(player.weapon.NameInText())] with an arm like this.")

/client/MouseUp(object, location, control, params)
    ..()
    if(!istype(mob, /mob/player))
        return
    var/list/click = params2list(params)
    var/mob/player/player = mob
    if(click["button"] == "right")
        player.is_peek_held = 0
        // Held: peek until the button is up. A short tap stays until the next one.
        if(player.wants_peek && world.time > peek_press_time + 3)
            player.StopPeeking()
        return
    if(click["button"] == "left")
        player.trigger_held = 0
        lifted = null
