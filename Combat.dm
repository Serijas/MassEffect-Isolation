// Fighting. Included by Objects.dm. These files belong together:
//
//   Combat.dm      Shared settings, the regular tick, sounds, admin tools for tests
//   Health.dm      Health of each body part, Stress, being knocked out, death
//   Gear.dm        Things to wear and carry: shields, armor, medi-gel, repair kits
//   Worn.dm        How hair, outfits and armor look on a character. It includes the three lists:
//                  Hairstyles.dm, Outfits.dm and Armor.dm
//   Loadout.dm     What a character brings into a round, from the tabs Outfitter and Loadout
//   Inventory.dm   Slots, bags, the target zone and the panel on the left
//   Pickup.dm      Dropping, throwing and picking up with the mouse, and the window Search
//   Weapons.dm     Guns, heat, thermal clips, shots and the mouse
//   HeldGun.dm     The gun in the hands of a character, and where its shots begin
//   ShotHoles.dm   The holes that shots burn into walls, cover and doors
//   Blood.dm       Blood on the floor and on walls
//   ShieldEffects.dm  What an energy shield looks and sounds like
//   Facing.dm      Facing someone with the mouse while walking
//   BodyParts.dm   The part of a body below the mouse
//   TargetMark.dm  The part that is hovered, and the crosshair while shooting
//   Cover.dm       Cover, peeking and suppression
//   CombatHud.dm   The reticle, the view around corners and the grey of suppression
//   Radial.dm      The ring on Shift with weapons, sidearms and later abilities
//   Stance.dm      Crouching, so far only as an icon, and lying prone
//
// Health, damage, armor and everything players see are whole numbers (Serijas): 0.5 goes
// up, 0.4 goes down. That is round(number, 1). Only shares, factors and times have decimals.
//
// The numbers worth changing are at the top of each file, and as variables of the
// types in Gear.dm and Weapons.dm. Times are tenths of a second.

// Conditions of a character.
#define LIFE_AWAKE 0
#define LIFE_OUT 1
#define LIFE_DEAD 2

// Cover from this value on cannot be seen over. Everything below is light cover.
#define COVER_LIGHT 50
#define COVER_SOLID 75
#define COVER_WALL 100

// What a weapon does to a part of the body that can't take any more, see Health.dm.
#define DAMAGE_BLUNT "blunt"
#define DAMAGE_SHARP "sharp"
// For explosions that throw splinters: half of the time blunt, half of the time sharp.
#define DAMAGE_SHRAPNEL "shrapnel"

#define COMBAT_TICK 2

// Above the vignette and the film grain, below the right-click menu.
#define BLACKOUT_PLANE 55
#define HUD_PLANE 60

// How many tiles far most sounds are heard. Weapons.dm needs it, too.
#define SOUND_REACH 18

// First, because Health.dm uses its STANCE_ names.
#include "Stance.dm"
#include "Health.dm"
#include "Gear.dm"
#include "Cover.dm"
#include "Weapons.dm"
#include "ShotHoles.dm"
#include "Blood.dm"
#include "ShieldEffects.dm"
#include "Facing.dm"
#include "BodyParts.dm"
#include "TargetMark.dm"
#include "Inventory.dm"
#include "Worn.dm"
#include "Loadout.dm"
#include "Pickup.dm"
#include "CombatHud.dm"

// Started in World.dm.
/proc/RunCombat()
    while(1)
        for(var/mob/player/person in world)
            person.CombatTick()
        sleep(COMBAT_TICK)

/mob/player/proc/CombatTick()
    if(is_ghosting && cover_dir)
        LeaveCover()
    if(worn_shield)
        worn_shield.Recharge(src)
    if(weapon)
        weapon.Cool()
    KeepCover()
    FaceAimTarget()
    CalmDown()
    SteadyAim()
    TendBody()
    TendBlood()
    ShowHeldGun()
    if(client)
        client.SendVitals()
        client.SendGear()
        client.UpdateSearch()
        client.ShowSuppression(IsDown() ? 0 : suppression)
        client.UpdateHover()
        client.UpdateMark()
        client.UpdateReticle()
        client.UpdateStance()
        client.UpdateRadial()
        client.CheckAimApart()
        client.ShowBlur()

// Able to act at all.
/mob/player/proc/CanAct()
    return !IsLying() && !is_ghosting && isturf(loc)

/mob/player/proc/CanReach(atom/thing)
    return CanAct() && z == thing.z && get_dist(src, thing) <= 1

// ---- Things that take a moment, such as a new thermal clip

/mob/player
    // What the character is busy with, for the panel. Only one thing at a time.
    var/tmp/work
    // How much of it is still to do, from 1 to 0.
    var/tmp/work_left = 0
    // What is used for it, so the panel shows it as in the hand.
    var/tmp/obj/item/used_thing

// Suppressed characters need longer. Returns 1 if nothing interrupted it.
/mob/player/proc/DoWork(label, duration, may_move = 0, obj/item/thing)
    if(work || !CanAct())
        return 0
    work = label
    used_thing = thing
    var/turf/place = loc
    var/left = duration
    work_left = 1
    while(left > 0 && CanAct() && (may_move || loc == place))
        sleep(1)
        left -= 1 / SlowFactor()
        work_left = max(0, left / duration)
    work = null
    used_thing = null
    return left <= 0 && CanAct()

// ---- Sounds

// Every sound has a dull twin for ears that ring. Tools\make_sounds.py makes both.
/proc/CombatSounds()
    var/static/list/sounds = list(
        "pistol" = list('sounds/pistol.ogg', 'sounds/pistol_dull.ogg'),
        "rifle" = list('sounds/rifle.ogg', 'sounds/rifle_dull.ogg'),
        "shotgun" = list('sounds/shotgun.ogg', 'sounds/shotgun_dull.ogg'),
        "mantis" = list('sounds/mantis.ogg', 'sounds/mantis_dull.ogg'),
        "incisor" = list('sounds/incisor.ogg', 'sounds/incisor_dull.ogg'),
        "mantis_impact" = list('sounds/mantis_impact.ogg', 'sounds/mantis_impact_dull.ogg'),
        "steam" = list('sounds/steam.ogg', 'sounds/steam_dull.ogg'),
        "steam_fine" = list('sounds/steam_fine.ogg', 'sounds/steam_fine_dull.ogg'),
        "ready" = list('sounds/ready.ogg', 'sounds/ready_dull.ogg'),
        "draw_sniper" = list('sounds/draw_sniper.ogg', 'sounds/draw_sniper_dull.ogg'),
        "draw_pistol" = list('sounds/draw_pistol.ogg', 'sounds/draw_pistol_dull.ogg'),
        "draw_rifle" = list('sounds/draw_rifle.ogg', 'sounds/draw_rifle_dull.ogg'),
        "draw_shotgun" = list('sounds/draw_shotgun.ogg', 'sounds/draw_shotgun_dull.ogg'),
        "holster" = list('sounds/holster.ogg', 'sounds/holster_dull.ogg'),
        "eject" = list('sounds/eject.ogg', 'sounds/eject_dull.ogg'),
        "insert" = list('sounds/insert.ogg', 'sounds/insert_dull.ogg'),
        "impact" = list('sounds/impact.ogg', 'sounds/impact_dull.ogg'),
        "shield_on" = list('sounds/shield_on.ogg', 'sounds/shield_on_dull.ogg'),
        "shield_hit1" = list('sounds/shield_hit1.ogg', 'sounds/shield_hit1_dull.ogg'),
        "shield_hit2" = list('sounds/shield_hit2.ogg', 'sounds/shield_hit2_dull.ogg'),
        "shield_hit3" = list('sounds/shield_hit3.ogg', 'sounds/shield_hit3_dull.ogg'),
        "shield_hit4" = list('sounds/shield_hit4.ogg', 'sounds/shield_hit4_dull.ogg'),
        "shield_hit5" = list('sounds/shield_hit5.ogg', 'sounds/shield_hit5_dull.ogg'),
        "shield_hit6" = list('sounds/shield_hit6.ogg', 'sounds/shield_hit6_dull.ogg'),
        "shield_crit1" = list('sounds/shield_crit1.ogg', 'sounds/shield_crit1_dull.ogg'),
        "shield_crit2" = list('sounds/shield_crit2.ogg', 'sounds/shield_crit2_dull.ogg'),
        "shield_crit3" = list('sounds/shield_crit3.ogg', 'sounds/shield_crit3_dull.ogg'),
        "shield_crit4" = list('sounds/shield_crit4.ogg', 'sounds/shield_crit4_dull.ogg'),
        "shield_crit5" = list('sounds/shield_crit5.ogg', 'sounds/shield_crit5_dull.ogg'),
        "shield_crit6" = list('sounds/shield_crit6.ogg', 'sounds/shield_crit6_dull.ogg'),
        "shield_down" = list('sounds/shield_down.ogg', 'sounds/shield_down_dull.ogg'),
        "flesh" = list('sounds/flesh.ogg', 'sounds/flesh_dull.ogg'),
        "detonation" = list('sounds/detonation.ogg', 'sounds/detonation_dull.ogg'))
    return sounds

// From this much suppression on, everything sounds dull.
#define DULL_FROM 35

// The pitch is a factor, and 1 leaves the sound as it is. The reach is in tiles.
/proc/CombatSound(atom/source, sound_name, volume = 60, pitch = 1, reach = SOUND_REACH)
    var/turf/place = TurfOf(source)
    if(!place)
        return
    var/list/sounds = CombatSounds()
    var/list/versions = sounds[sound_name]
    for(var/client/listener)
        var/mob/player/person = listener.mob
        if(!istype(person) || !person.loc || person.z != place.z || person.life_state == LIFE_DEAD)
            continue
        var/distance = get_dist(person, place)
        if(distance > reach)
            continue
        var/is_dull = person.suppression >= DULL_FROM || person.IsDown()
        var/sound/heard = sound(versions[is_dull ? 2 : 1])
        heard.volume = volume * (1 - distance / (reach + 4)) * (is_dull ? 0.8 : 1)
        if(pitch != 1)
            heard.frequency = pitch
        heard.pan = max(-70, min(70, (place.x - person.x) * 10))
        listener << heard

// ---- Admin tools for trying it all out

/client/proc/CombatKit()
    set name = "Combat Kit"
    set category = "Admin"
    if(!HasPower(RANK_ADMIN))
        return
    var/list/guns = WeaponModels()
    var/chosen = AskChoice("You also get an outfit, bags, armor, a helmet, a shield, a Predator, thermal clips, medi-gel and a repair kit.", "Combat Kit", guns)
    if(!chosen || !HasPower(RANK_ADMIN))
        return
    var/mob/player/player = mob
    var/gun = guns[chosen]
    // The bags first, so there is room for the rest. Outfits and armor by their name in text2path(),
    // because they may be deleted from their lists. What is gone is left out.
    var/outfit = player.Worn("outfit") ? null : text2path("/obj/item/bag/outfit/work_overalls")
    for(var/path in list(outfit, /obj/item/bag/belt, /obj/item/bag/backpack, text2path("/obj/item/armor/medium"), text2path("/obj/item/armor/helmet/medium"), /obj/item/shield/standard, /obj/item/weapon/pistol/predator, gun))
        if(path)
            player.Wear(new path(player))
    for(var/path in list(/obj/item/thermal_clip, /obj/item/thermal_clip, /obj/item/thermal_clip, /obj/item/thermal_clip, /obj/item/medigel, /obj/item/medigel, /obj/item/repair_kit))
        var/obj/item/thing = new path(player.loc)
        player.Stow(thing)
    player.RefreshGear()
    LogAdmin("took a combat kit with [chosen]")

/client/proc/TrainingDummy()
    set name = "Training Dummy"
    set category = "Admin"
    if(!HasPower(RANK_ADMIN))
        return
    var/turf/tile = get_step(mob, mob.dir)
    if(!SpawnIsFree(tile))
        ChatLine("There is no free tile in front of you.")
        return
    new /mob/player/dummy(tile)
    LogAdmin("placed a training dummy at [tile.x], [tile.y], [tile.z]")
    ChatLine("Right-click the dummy to make it shoot at people or to remove it.")

// Wakes up by itself like everyone, comes back even from death, and can shoot at any
// part of the body, so one person can test everything.
/mob/player/dummy
    name = "Training dummy"
    var/tmp/is_hostile = 0
    var/tmp/next_burst = 0
    var/tmp/get_up_time = 0
    // When it stands up after a shotgun has thrown it to the floor.
    var/tmp/stand_up_time = 0

/mob/player/dummy/New()
    ..()
    SetBody("Human", "Male")
    // By name like in CombatKit(), because outfits and armor may be deleted.
    for(var/path in list(text2path("/obj/item/bag/outfit/station_jumpsuit"), /obj/item/weapon/rifle/avenger, text2path("/obj/item/armor/light"), /obj/item/shield/light))
        if(path)
            Wear(new path(src))
    // It has no player who could draw it.
    is_drawn = 1
    SightChanged()

/mob/player/dummy/CombatTick()
    ..()
    if(IsDead())
        if(!get_up_time)
            get_up_time = world.time + 100
        else if(world.time >= get_up_time)
            get_up_time = 0
            Restore()
        return
    if(IsDown())
        return
    // Nobody plays it, so it gets up by itself.
    if(stance == STANCE_PRONE && !is_tripped)
        if(!stand_up_time)
            stand_up_time = world.time + 30
        else if(world.time >= stand_up_time)
            stand_up_time = 0
            SwitchStance(STANCE_PRONE)
    else
        stand_up_time = 0
    if(!is_hostile || !weapon || world.time < next_burst)
        return
    next_burst = world.time + rand(25, 40)
    var/mob/player/goal
    for(var/mob/player/person in view(9, src))
        if(person.client && person.CanAct() && (!goal || get_dist(src, person) < get_dist(src, goal)))
            goal = person
    if(goal)
        spawn(0)
            Burst(goal)

/mob/player/dummy/proc/Burst(mob/player/goal)
    aim_zone = pick(AimZones())
    for(var/i in 1 to 6)
        if(!goal || !goal.CanAct() || !CanAct() || !weapon || world.time < thrown_until)
            return
        // Its gun never gets hot.
        weapon.heat = 0
        aim_angle = AngleTo((goal.x - x) * world.icon_size, (goal.y - y) * world.icon_size)
        weapon.Fire(src, goal)
        sleep(weapon ? weapon.fire_delay : 1)

/mob/player/dummy/ContextActions(mob/player/user)
    . = ..()
    if(user.client && user.client.HasPower(RANK_ADMIN))
        . += is_hostile ? "Hold fire" : "Open fire"
        . += "Remove"

/mob/player/dummy/DoContextAction(action, mob/player/user)
    if(!(action in list("Hold fire", "Open fire", "Remove")))
        return ..()
    if(!user.client || !user.client.HasPower(RANK_ADMIN))
        return
    if(action == "Remove")
        del(src)
        return
    is_hostile = action == "Open fire"
