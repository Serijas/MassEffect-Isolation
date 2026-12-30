// Health of the body parts, Stress, being knocked out and death. Included by Combat.dm.
//
// A hit goes through three layers: first the shield, then the armor, then the part of
// the body that was aimed at. What a part can't take any more is lost, so shots at an
// arm never empty the chest.
//   Shield  takes all of the damage, and recharges by itself after a pause.
//   Armor   loses only ARMOR_SHARE of the damage, and has to be repaired.
//   Body    seven parts with their own health, together 200 for a human. See RaceHealth().
//
// The rules are Serijas's (26 December). The shares are those of the part itself:
//   Any part               a shot adds STRESS_HEALTH_SHOT percent Stress, or STRESS_ARMOR_SHOT
//                          if the armor stops all of it. The barrier alone adds nothing.
//                          Every pellet counts like a shot of its own
//               below 50%  every hit there adds more Stress, by its damage
//   Arm         at 25%     hangs down: a long gun needs both arms, a pistol one
//   Leg         at 25%     walking is a little slower
//   Head        at 50%     blurred sight
//               at 25%     may fall over while walking
//               below 15%  knocked out at once
//   Chest, stomach  at 15% every hit is a strain: a lot of Stress at once. At 0 knocked out
//   Stress      at 100%    collapses after COLLAPSE_DELAY, or see CARDIAC ARREST. The pulse below the
//                          figure in GearWindow.html shows it.
// While someone is knocked out, every part below HEAL_SHARE slowly heals up to it, and
// then they wake up. An arm or leg at 0 stays at 0. Medi-gel heals more.
//
// RECOVERY of Stress (Serijas, 27 December): STRESS_FADE percent in STRESS_FADE_TIME, from
// STRESS_REST after the last hit that caused Stress, but not under fire. That is while
// shots hit or pass closely, see AddSuppression(). Getting into cover starts COVER_FADE
// percent per second for COVER_REST at once, also under fire, but only once in COVER_REST_PAUSE.
// Leaving the cover or rising from it to peek ends it. Nothing recovers while head, chest or stomach bleeds. While
// only arms or legs bleed, it recovers in cover, but not outside.
//
// WOUNDED: any part that is shot down to 0 (Serijas). It is wounded until it has more than
// WOUND_CLOSED of its health again, which takes medi-gel, or until it is maimed.
//   Chest and stomach  the same as maimed, but it ends with the wound
//   Head, arms, legs   nothing besides the thresholds above
// BLEEDING: every hit that leaves a part at 0 makes it bleed until someone uses medi-gel.
// One dose stops all bleeding, also of maimed and lost parts. Every bleeding part adds 1%
// Stress in BLEED_TIME, also to someone who is knocked out. In cover arms and legs take
// BLEED_TIME_COVER for it, as long as head, chest and stomach don't bleed.
// CARDIAC ARREST: at 100% Stress with a bleeding head, chest or stomach the character dies
// after COLLAPSE_DELAY, instead of being knocked out (Serijas). Hits alone don't do that:
// with such a wound they stop at HIT_STRESS_LIMIT, and only the bleeding goes on to 100%.
//
// MAIMED: a part that is at 0 and takes a single hit of at least maim_share times its
// maximum. All pellets of one shot are a single hit, and weaker hits never maim.
// Medi-gel can't heal a maimed part, only Restore() for now.
//   Head    blurred sight, nausea, falls over now and then
//   Chest   hard to breathe, coughs now and then
//   Arm     holds no gun, but still picks things up
//   Leg     walking is 25% slower, 50% with both, and no running
//   Stomach doubles over in pain now and then, and no running
//
// FATAL WOUND: all damage a head, chest or stomach can't take any more adds up, also what
// is left over from the hit that empties it, and that of weapons too weak to maim (Serijas).
// At FATAL_SHARE_VITAL times its maximum the wound is fatal. So it takes twice the maximum
// from full health to death, in several hits or a single one. For a human that is 30 at the
// head, 100 at the chest and 70 at the stomach. Besides that only cardiac arrest kills. Waking up or medi-gel
// starts the count again, unless the part is maimed. A hit that could maim one of these
// parts is nearly always fatal already.
//
// THE DEAD can still be damaged (Serijas): their parts lose health, get maimed and are lost
// by the same rules, and barrier and armor still take their share. They feel no Stress, and
// nothing bleeds on besides the blood on the floor, see Blood.dm. Where a part is gone, the
// shot hits what is beside it, see PartHit().
//
// LOST: the same limit, but only if the weapon of that hit destroys parts (Weapons.dm). An
// arm or leg only counts from the hit that maims it, up to FATAL_SHARE times its maximum.
// Without that a body stays whole, and an arm or leg stays maimed until such a weapon
// hits it.
//   Blunt (shotgun)              the part bursts and is "disfigured"
//   Sharp (blades, none so far)  the part is "severed", and an arm or leg drops
//   Shrapnel (explosions)        one of the two, 50% each
// A single hit of FATAL_SHARE times the maximum with such a weapon does it at once, also
// to an arm or leg that was unhurt.
// Both have the same effects:
//   Head, chest, stomach   death as above
//   Arm     can't do anything any more
//   Leg     the character can only crawl, 75% slower

// How much of the damage armor loses. Armor piercers can pass a higher number.
#define ARMOR_SHARE 0.4

// Shares of a part's health, from 0 to 1.
#define PART_HURT 0.5
#define PART_USELESS 0.25
#define PART_CRITICAL 0.15

// Percent of Stress for each hit that armor stops, and for each one that reaches the health.
// Every pellet counts, also in one blast.
#define STRESS_ARMOR_SHOT 1
#define STRESS_HEALTH_SHOT 2
// On top of that, percent of Stress for each point of damage to a part that is below PART_HURT.
#define STRESS_PER_DAMAGE 1.5
// And for each hit on a critical chest or stomach.
#define STRESS_STRAIN 20
// Tenths of a second without a hit that causes Stress before it fades, and how much percent
// it loses in how many tenths of a second.
#define STRESS_REST 50
#define STRESS_FADE 2
#define STRESS_FADE_TIME 50
// Getting into cover: percent per second, for how long, and how long until it works again.
#define COVER_FADE 15
#define COVER_REST 50
#define COVER_REST_PAUSE 600

// Tenths of a second between 100% Stress and the collapse.
#define COLLAPSE_DELAY 20

// While knocked out, badly hurt parts heal up to this share, by this many percent of
// the part per second. They do it in whole points, so a small part waits longer for one.
#define HEAL_SHARE 0.3
#define REGENERATION 1
// Tenths of a second. Nobody wakes up earlier, except with medi-gel.
#define KNOCKED_OUT_LEAST 100

// Times the maximum of a part, for all damage since it was empty (head, chest and stomach)
// or maimed (arms and legs).
#define FATAL_SHARE_VITAL 1
#define FATAL_SHARE 3

// A wound ends above this share of the part's health.
#define WOUND_CLOSED 0.5
// Tenths of a second in which one bleeding part adds 1% Stress.
#define BLEED_TIME 20
// The same in cover, while only arms and legs bleed.
#define BLEED_TIME_COVER 100
// Percent of Stress that hits can reach while head, chest or stomach bleeds.
#define HIT_STRESS_LIMIT 90

// How much slower walking is, from 0 to 1.
#define USELESS_LEG_SLOWS 0.15
#define MAIMED_LEG_SLOWS 0.25
#define CRAWLING_SLOWS 0.75

// Percent for each step with a badly hurt head, and how long to get up again.
#define TRIP_CHANCE 8
#define TRIP_CHANCE_RUNNING 15
#define TRIP_TIME 15

/mob/player
    // A human. FitBody() makes it fit for other races. The names are those of
    // AimZones() in Inventory.dm.
    var/list/body_max = list("head" = 15, "torso" = 50, "stomach" = 35, "left_arm" = 25, "right_arm" = 25, "left_leg" = 25, "right_leg" = 25)
    // Times that maximum: the least damage of one hit that maims a part at 0.
    var/list/maim_share = list("head" = 1.2, "torso" = 2, "stomach" = 2, "left_arm" = 1.5, "right_arm" = 1.5, "left_leg" = 1.5, "right_leg" = 1.5)
    var/list/body_health = list("head" = 15, "torso" = 50, "stomach" = 35, "left_arm" = 25, "right_arm" = 25, "left_leg" = 25, "right_leg" = 25)
    // Damage beyond 0, see FATAL WOUND above.
    var/list/body_excess = list("head" = 0, "torso" = 0, "stomach" = 0, "left_arm" = 0, "right_arm" = 0, "left_leg" = 0, "right_leg" = 0)
    // Names of the parts that are maimed.
    var/list/maimed_parts = list()
    // Names of the parts that are wounded, and of those that bleed.
    var/list/wounded_parts = list()
    var/list/bleeding_parts = list()
    // Parts that are gone = "disfigured" or "severed".
    var/list/lost_parts = list()
    // Parts that were at 0 since the character went down. What grows back until the
    // character wakes up does not protect from being maimed.
    var/tmp/list/emptied = list()
    // Part = when it heals the next point, while knocked out.
    var/tmp/list/next_point = list()
    var/tmp/next_nausea = 0
    var/tmp/next_cough = 0
    var/tmp/next_cramp = 0
    // From 0 to 100, shown as whole percent. Stays at 100 for whoever was knocked out by it.
    var/stress = 0
    // When Stress makes the character collapse, or 0.
    var/tmp/collapse_time = 0
    var/tmp/life_state = LIFE_AWAKE
    var/tmp/stressed_until = 0
    // The fast recovery in cover, and when it can start again.
    var/tmp/cover_rest_until = 0
    var/tmp/next_cover_rest = 0
    var/tmp/knocked_out_time = 0
    var/tmp/may_wake_time = 0
    var/tmp/is_tripped = 0
    // Went down while crawling, so the body stays as it lay.
    var/tmp/fell_prone = 0

/mob/player/proc/IsDown()
    return life_state != LIFE_AWAKE

/mob/player/proc/IsDead()
    return life_state == LIFE_DEAD

// On the floor for any reason.
/mob/player/proc/IsLying()
    return IsDown() || is_tripped

// Crawling, by choice or without a leg.
/mob/player/proc/IsProne()
    return stance == STANCE_PRONE || IsLost("left_leg") || IsLost("right_leg")

// Looks like someone on the floor.
/mob/player/proc/IsFlat()
    return IsLying() || IsProne()

// ---- The parts

// All parts of a body together (Serijas). Every part gets the same share as that of a
// human, so a turian has 1.3 times as much everywhere. Races not listed have 200. What
// rounding adds or takes away is made up by the chest, so the total is exact.
/proc/RaceHealth()
    var/static/list/totals = list(
        "Human" = 200,
        "Asari" = 200,
        "Turian" = 260,
        "Krogan" = 300,
        "Salarian" = 180,
        "Quarian" = 200)
    return totals

/proc/RaceBody(race)
    var/list/totals = RaceHealth()
    var/list/parts = list("head" = 15, "torso" = 50, "stomach" = 35, "left_arm" = 25, "right_arm" = 25, "left_leg" = 25, "right_leg" = 25)
    var/total = totals[race] || 200
    var/for_chest = total
    for(var/part in parts)
        parts[part] = round(parts[part] * total / 200, 1)
        if(part != "torso")
            for_chest -= parts[part]
    parts["torso"] = for_chest
    return parts

// The least damage of one hit that maims a part at 0.
/mob/player/proc/MaimingDamage(part)
    return round(body_max[part] * maim_share[part], 1)

// The damage beyond 0 that makes a wound fatal.
/mob/player/proc/FatalDamage(part)
    return body_max[part] * (IsVital(part) ? FATAL_SHARE_VITAL : FATAL_SHARE)

// Nobody lives without these.
/proc/IsVital(part)
    return part == "head" || part == "torso" || part == "stomach"

// From one maximum to another. What is not empty never gets empty by that.
/proc/ScaledPoints(points, factor)
    return points > 0 ? max(1, round(points * factor, 1)) : 0

// Called by SetBody(). Whoever is hurt stays hurt to the same share.
/mob/player/proc/FitBody()
    var/list/new_max = RaceBody(race)
    for(var/part in new_max)
        var/factor = new_max[part] / body_max[part]
        body_health[part] = ScaledPoints(body_health[part], factor)
        body_excess[part] = ScaledPoints(body_excess[part], factor)
    body_max = new_max

// How much of a part is left, from 0 to 1.
/mob/player/proc/PartShare(part)
    return body_health[part] / body_max[part]

/mob/player/proc/PartWorks(part)
    return PartShare(part) > PART_USELESS

/mob/player/proc/IsMaimed(part)
    return part in maimed_parts

// Hard to breathe with such a chest, and cramps with such a stomach.
/mob/player/proc/HasBadWound(part)
    return (part in wounded_parts) || IsMaimed(part)

/mob/player/proc/IsLost(part)
    return part in lost_parts

/mob/player/proc/TotalHealth()
    . = 0
    for(var/part in body_health)
        . += body_health[part]

/mob/player/proc/MaxHealth()
    . = 0
    for(var/part in body_max)
        . += body_max[part]

// Is there anything medi-gel can heal?
/mob/player/proc/IsHurt()
    if(bleeding_parts.len)
        return 1
    for(var/part in body_health)
        if(body_health[part] < body_max[part] && !IsMaimed(part))
            return 1
    return 0

// The part that is hurt worst. Medi-gel only asks for those it can heal.
/mob/player/proc/LowestPart(only_healable = 0)
    for(var/part in body_health)
        if(only_healable && IsMaimed(part))
            continue
        if(!. || PartShare(part) < PartShare(.))
            . = part

/mob/player/proc/ArmCarries(arm)
    return PartWorks(arm) && !IsMaimed(arm)

// A pistol needs one arm, everything longer needs both.
/mob/player/proc/CanLift(obj/item/weapon/gun)
    return ArmCarries("left_arm") + ArmCarries("right_arm") >= (gun.FitsSlot("sidearm") ? 1 : 2)

// For picking up and using things, any arm that is still there will do.
/mob/player/proc/CheckHand()
    if(!IsLost("left_arm") || !IsLost("right_arm"))
        return 1
    ChatLine("You have no arm left to do that.")
    return 0

/mob/player/proc/CanRun()
    return !IsProne() && !IsMaimed("left_leg") && !IsMaimed("right_leg") && !HasBadWound("stomach")

// The time of a step is multiplied by this. 1 is normal.
/mob/player/proc/LegFactor()
    var/speed = 1
    if(IsProne())
        speed -= CRAWLING_SLOWS
    else
        for(var/leg in list("left_leg", "right_leg"))
            if(IsMaimed(leg))
                speed -= MAIMED_LEG_SLOWS
            else if(!PartWorks(leg))
                speed -= USELESS_LEG_SLOWS
    return 1 / speed

/mob/player/proc/HasBlurredSight()
    return !IsDown() && !is_ghosting && (PartShare("head") <= PART_HURT || IsMaimed("head"))

// ---- Damage

// The zone is a part of the body, or null for damage from everywhere. destroys is
// DAMAGE_BLUNT, DAMAGE_SHARP, DAMAGE_SHRAPNEL or nothing, for a weapon that leaves parts whole.
// shield_spots and is_critical are only for the effects of a barrier, see ShieldEffects.dm.
// All pellets of one blast come together, and shots is how many of them hit. Returns 1 if some
// of it reached the body.
/mob/player/proc/TakeDamage(amount, armor_share = ARMOR_SHARE, zone, destroys, shots = 1, list/shield_spots, is_critical = 0)
    if(amount <= 0 || is_ghosting)
        return 0
    last_hit_zone = zone
    var/whole = amount
    if(worn_shield)
        amount = worn_shield.Absorb(amount, src, shield_spots, is_critical)
    // How many shots get past the barrier, and then past the armor, one after another.
    var/past_barrier = min(shots, -round(-amount * shots / whole))
    if(worn_helmet && zone == "head")
        amount = worn_helmet.Absorb(amount, armor_share, src)
    if(worn_armor)
        amount = worn_armor.Absorb(amount, armor_share, src)
    amount = round(amount, 1)
    var/past_armor = min(past_barrier, -round(-amount * shots / whole))
    var/shot_stress = past_armor * STRESS_HEALTH_SHOT + (past_barrier - past_armor) * STRESS_ARMOR_SHOT
    if(amount <= 0)
        HitStress(shot_stress)
        return 0
    SprayBlood()
    HurtBody(amount, zone, destroys, shot_stress)
    return 1

// Where a part is missing, the shot hits what is beside it. Null if that is gone, too.
/mob/player/proc/PartHit(part)
    var/static/list/beside = list("head" = "torso", "left_arm" = "torso", "right_arm" = "torso", "torso" = "stomach", "left_leg" = "stomach", "right_leg" = "stomach", "stomach" = "torso")
    for(var/i in 1 to 3)
        if(!IsLost(part))
            return part
        part = beside[part]
    return null

/mob/player/proc/HurtBody(amount, zone, destroys, new_stress = STRESS_HEALTH_SHOT)
    var/list/bled_before = bleeding_parts.Copy()
    var/was_bleeding_out = IsBleedingOut()
    if(zone in body_health)
        zone = PartHit(zone)
        if(!zone)
            return
    if(zone in body_health)
        new_stress += HurtPart(zone, amount, destroys)
    else
        // Everywhere: large parts get more of it.
        var/list/parts = list()
        var/most = 0
        for(var/part in body_health)
            if(!IsLost(part))
                parts += part
                most += body_max[part]
        var/so_far = 0
        var/given = 0
        for(var/part in parts)
            // In whole points that are exactly the damage together.
            so_far += body_max[part]
            var/points = round(amount * so_far / most, 1) - given
            given += points
            if(points > 0)
                new_stress += HurtPart(part, points, destroys)
    TellBleeding(bled_before)
    // Also for the Stress of the hits before this one.
    if(IsBleedingOut() && !was_bleeding_out)
        stress = min(stress, HIT_STRESS_LIMIT)
        collapse_time = 0
    HitStress(new_stress)
    CheckKnockOut()

/mob/player/proc/HitStress(amount)
    if(IsDown())
        return
    if(IsBleedingOut())
        amount = min(amount, max(0, HIT_STRESS_LIMIT - stress))
    AddStress(amount)

// Returns the Stress it causes.
/mob/player/proc/HurtPart(part, amount, destroys)
    . = 0
    var/did_work = PartWorks(part)
    var/was_empty = body_health[part] <= 0 || (part in emptied)
    // What the part can't take any more.
    var/beyond = max(0, amount - body_health[part])
    body_health[part] = max(0, body_health[part] - amount)
    if(body_health[part] <= 0)
        emptied |= part
        if(!IsDead())
            bleeding_parts |= part
        if(!IsMaimed(part))
            wounded_parts |= part
    var/share = PartShare(part)
    if(share < PART_HURT)
        . += round(amount * STRESS_PER_DAMAGE, 1)
    // For each of the two, so an explosion can cause it twice.
    if((part in list("torso", "stomach")) && share <= PART_CRITICAL)
        . += STRESS_STRAIN
    // Such a hit is fatal by itself, even if the part was unhurt.
    if(destroys && amount >= body_max[part] * FATAL_SHARE)
        body_excess[part] = max(body_excess[part] + beyond, body_max[part] * FATAL_SHARE)
        CheckFatal(part, destroys)
        return
    if(IsMaimed(part))
        body_excess[part] += beyond
        CheckFatal(part, destroys)
        return
    if(was_empty && amount >= MaimingDamage(part))
        maimed_parts |= part
        wounded_parts -= part
        body_excess[part] += max(beyond, 1)
        if(CheckFatal(part, destroys))
            return
        ShowToWatchers("[NameMarkup("'s")] [PartName(part)] is maimed.", src)
        if(!IsDead())
            ChatLine("<b>Your [PartName(part)] is maimed.</b> Medi-gel can't heal that.")
        return
    if(IsVital(part))
        body_excess[part] += beyond
        if(CheckFatal(part, destroys))
            return
    if(did_work && !PartWorks(part) && !IsDown())
        switch(part)
            if("left_arm", "right_arm")
                ChatLine("<b>Your [PartName(part)] goes limp.</b>")
            if("left_leg", "right_leg")
                ChatLine("<b>Your [PartName(part)] gives way.</b>")

/proc/PartName(part)
    var/list/names = AimZones()
    return lowertext(names[part])

// ---- Fatal wounds and lost parts

// Returns 1 if the part is lost or the character dies of it.
/mob/player/proc/CheckFatal(part, destroys)
    if(body_excess[part] < FatalDamage(part))
        return 0
    if(destroys)
        LosePart(part, destroys)
        return 1
    if(IsDead() || !IsVital(part))
        return 0
    ShowHit(src, "blood")
    ShowToWatchers("[NameMarkup("'s")] [PartName(part)] has <b>a fatal wound.</b>", src)
    ChatLine("<b>The wound to your [PartName(part)] is fatal.</b>")
    Die()
    return 1

/mob/player/proc/LosePart(part, destroys)
    var/is_cut = destroys == DAMAGE_SHARP || (destroys == DAMAGE_SHRAPNEL && prob(50))
    maimed_parts |= part
    wounded_parts -= part
    lost_parts[part] = is_cut ? "severed" : "disfigured"
    ShowHit(src, "blood")
    CombatSound(src, "flesh", 80)
    if(part in list("head", "torso", "stomach"))
        ShowToWatchers("[NameMarkup("'s")] <b>[PartName(part)] [is_cut ? "is severed!" : "bursts open!"]</b>", src)
        if(!IsDead())
            Die()
        return
    ShowToWatchers("[NameMarkup("'s")] <b>[PartName(part)] [is_cut ? "is severed!" : "bursts open!"]</b>", src)
    if(!IsDead())
        ChatLine("<b>Your [PartName(part)] [is_cut ? "is severed!" : "bursts open. It is disfigured."]</b>")
    trigger_held = 0
    var/is_leg = part == "left_leg" || part == "right_leg"
    if(is_cut)
        DropLimb(is_leg ? "leg" : "arm")
    if(!is_leg)
        return
    is_running = 0
    // Whoever is on the floor already stays as they lie.
    if(!IsLying() && stance != STANCE_PRONE && !IsLost(part == "left_leg" ? "right_leg" : "left_leg"))
        LieDown()
        ChatLine("You can only crawl now.")

// Down into crawling, awake.
/mob/player/proc/LieDown()
    LeaveCover()
    StopStaggering()
    ResetShuffle()
    TipOver()

// On a random free tile beside the character, or below them if there is none.
/mob/player/proc/DropLimb(kind)
    if(!isturf(loc))
        return
    var/list/places = list()
    for(var/turf/tile in orange(1, src))
        if(SpawnIsFree(tile))
            places += tile
    var/obj/item/limb/limb = new(places.len ? pick(places) : loc)
    limb.Become(kind, icon_state, color)

// Limbs.dmi is cut out of Bodies.dmi by Tools\make_limbs.py, so run that again after
// the bodies are redrawn.
/obj/item/limb
    name = "Severed arm"
    desc = "It belonged to someone."
    icon = 'Limbs.dmi'
    icon_state = "human_male_arm"
    grid_w = 3

/obj/item/limb/proc/Become(kind, body, skin)
    name = "Severed [kind]"
    icon_state = "[body]_[kind]"
    grid_w = kind == "leg" ? 4 : 3
    // The same colors as the body it comes from.
    color = skin

/obj/item/limb/SavedVars()
    return ..() + list("name", "icon_state", "color", "grid_w")

// ---- Bleeding

// After a hit, for the parts that did not bleed before.
/mob/player/proc/TellBleeding(list/bled_before)
    if(IsDead())
        return
    for(var/part in bleeding_parts - bled_before)
        ShowToWatchers("[NameMarkup("'s")] [PartName(part)] is bleeding.", src)
        ChatLine("<b>Your [PartName(part)] is bleeding.</b> Only medi-gel stops it.")

// With one of these the heart can stop.
/mob/player/proc/IsBleedingOut()
    for(var/part in bleeding_parts)
        if(IsVital(part))
            return 1
    return 0

// Called by TendBody(). 100% Stress ends in a collapse, or in cardiac arrest.
/mob/player/proc/TendHeart()
    if(bleeding_parts.len && !is_ghosting)
        stress = min(100, stress + bleeding_parts.len * COMBAT_TICK / (IsDugIn() && !IsBleedingOut() ? BLEED_TIME_COVER : BLEED_TIME))
    if(!collapse_time)
        CheckStress()
    else if(world.time >= collapse_time)
        collapse_time = 0
        if(IsBleedingOut())
            ShowToWatchers("[NameMarkup("'s")] heart stops.", src)
            ChatLine("<b>Your heart stops.</b>")
            Die()
        else if(!IsDown())
            KnockOut()

/mob/player/proc/CheckStress()
    if(stress < 100 || collapse_time || is_ghosting)
        return
    if(IsBleedingOut())
        collapse_time = world.time + COLLAPSE_DELAY
        ChatLine("<b>Your heart is about to stop.</b>")
    else if(!IsDown())
        collapse_time = world.time + COLLAPSE_DELAY
        ChatLine("<b>Your heart races. You are about to collapse.</b>")

// ---- What a bad head, chest and stomach do now and then. Called by TendBody().

/mob/player/proc/SufferMaimed()
    if(is_ghosting || !isturf(loc))
        return
    if(IsMaimed("head"))
        if(!next_nausea)
            next_nausea = world.time + rand(80, 150)
        else if(world.time >= next_nausea)
            next_nausea = world.time + rand(200, 400)
            if(prob(40) && !IsFlat())
                Trip()
            else
                FeelSick()
    if(HasBadWound("torso"))
        if(!next_cough)
            next_cough = world.time + rand(50, 100)
        else if(world.time >= next_cough)
            next_cough = world.time + rand(120, 300)
            ShowToWatchers(FormatChatAction("coughs and struggles for breath."), src)
            ChatLine("You cough. Every breath is hard.")
            if(!IsFlat())
                StartGesture("flinch")
    if(HasBadWound("stomach"))
        if(!next_cramp)
            next_cramp = world.time + rand(50, 100)
        else if(world.time >= next_cramp)
            next_cramp = world.time + rand(150, 300)
            ShowToWatchers(FormatChatAction("doubles over in pain."), src)
            ChatLine("Pain shoots through your stomach.")
            if(!IsFlat())
                StartGesture("double")

/mob/player/proc/FeelSick()
    ShowToWatchers(FormatChatAction("sways and looks sick."), src)
    ChatLine("You feel sick, and everything sways.")
    if(IsFlat() || stagger_id)
        return
    StartStaggering()
    var/my_id = stagger_id
    spawn(40)
        if(stagger_id == my_id)
            StopStaggering()

/mob/player/proc/AddStress(amount)
    if(amount <= 0)
        return
    stress = min(100, stress + amount)
    stressed_until = world.time + STRESS_REST

// Called when the character gets into cover or back down behind it. It is not used up while it could not help.
/mob/player/proc/StartCoverRest()
    if(world.time < next_cover_rest || stress <= 0 || IsBleedingOut())
        return
    cover_rest_until = world.time + COVER_REST
    next_cover_rest = world.time + COVER_REST_PAUSE

// How much Stress goes away in this tick.
/mob/player/proc/StressFade()
    if(collapse_time || IsBleedingOut() || (bleeding_parts.len && !IsDugIn()))
        return 0
    if(world.time < cover_rest_until)
        return COVER_FADE * COMBAT_TICK / 10
    // Under fire, or hit a moment ago.
    if(world.time < stressed_until || world.time < suppressed_until)
        return 0
    return STRESS_FADE * COMBAT_TICK / STRESS_FADE_TIME

// One dose stops all bleeding. Then it goes to whatever is hurt worst, point by point, but
// not to maimed parts.
/mob/player/proc/Heal(amount)
    if(IsDead())
        return
    if(bleeding_parts.len)
        bleeding_parts = list()
        ShowToWatchers("[NameMarkup()] is no longer bleeding.", src)
        ChatLine("The bleeding stops.")
    while(amount > 0 && IsHurt())
        var/part = LowestPart(1)
        var/points = min(amount, 1, body_max[part] - body_health[part])
        body_health[part] += points
        emptied -= part
        body_excess[part] = 0
        if(PartShare(part) > WOUND_CLOSED)
            wounded_parts -= part
        amount -= points
    may_wake_time = 0

// ---- Knocked out, and awake again

// Called by the regular tick.
/mob/player/proc/TendBody()
    if(IsDead())
        return
    TendHeart()
    if(IsDead())
        return
    if(!IsDown())
        SufferMaimed()
        stress = max(0, stress - StressFade())
        return
    var/is_healing = 0
    for(var/part in body_health)
        // Only head, chest and stomach come back from nothing.
        if(body_health[part] <= 0 && !(part in list("head", "torso", "stomach")))
            continue
        var/goal = round(body_max[part] * HEAL_SHARE, 1)
        var/pause = 1000 / (body_max[part] * REGENERATION)
        if(body_health[part] >= goal)
            next_point[part] = world.time + pause
        else if(world.time >= next_point[part])
            body_health[part]++
            next_point[part] += pause
        if(body_health[part] < goal)
            is_healing = 1
    if(world.time >= may_wake_time && !is_healing && !collapse_time)
        WakeUp()

/mob/player/proc/CheckKnockOut()
    if(IsDown())
        return
    if(PartShare("head") < PART_CRITICAL || body_health["torso"] <= 0 || body_health["stomach"] <= 0)
        KnockOut()
    CheckStress()

/mob/player/proc/KnockOut()
    knocked_out_time = world.time
    may_wake_time = world.time + KNOCKED_OUT_LEAST
    for(var/part in body_max)
        next_point[part] = world.time + 1000 / (body_max[part] * REGENERATION)
    life_state = LIFE_OUT
    FallDown()
    ShowToWatchers(FormatChatAction("collapses."), src)
    ChatLine("<b>You are knocked out.</b> Your body recovers by itself, and medi-gel from someone else is faster.")
    if(IsBleedingOut())
        ChatLine("<b>You are bleeding.</b> Without medi-gel your heart will stop.")
    LifeStateChanged()

/mob/player/proc/Die()
    var/was_down = IsDown()
    life_state = LIFE_DEAD
    if(bleeding_parts.len)
        KeepDripping()
    bleeding_parts = list()
    if(!was_down)
        FallDown()
    ShowToWatchers(FormatChatAction("stops breathing."), src)
    ChatLine("<b>You are dead.</b> Leave Body, in the tab Combat, takes you back to the title screen.")
    verbs |= /mob/player/proc/LeaveBody
    LifeStateChanged()

/mob/player/proc/WakeUp()
    life_state = LIFE_AWAKE
    emptied = list()
    for(var/part in body_excess)
        if(!IsMaimed(part))
            body_excess[part] = 0
    // Sleep does not help against a wound that could stop the heart.
    if(!IsBleedingOut())
        stress = 0
    verbs -= /mob/player/proc/LeaveBody
    if(!is_ghosting)
        density = initial(density)
    ShowOffset()
    ShowToWatchers(FormatChatAction("comes round."), src)
    ChatLine("You wake up.")
    LifeStateChanged()

/mob/player/proc/LifeStateChanged()
    if(client)
        client.ShowBlackout()
        client.RefreshPanel()

/mob/player/proc/FallDown()
    var/was_standing = !is_tripped && !IsProne()
    fell_prone = IsProne()
    trigger_held = 0
    is_running = 0
    is_tripped = 0
    collapse_time = 0
    LeaveCover()
    StopStaggering()
    ResetShuffle()
    // People can step over someone on the floor.
    density = 0
    ShowOffset()
    if(was_standing)
        TipOver()

// Everything as new, also for the dead. Only for admins and training dummies.
/mob/player/proc/Restore()
    body_health = body_max.Copy()
    for(var/part in body_excess)
        body_excess[part] = 0
    maimed_parts = list()
    lost_parts = list()
    wounded_parts = list()
    bleeding_parts = list()
    emptied = list()
    next_nausea = 0
    next_cough = 0
    next_cramp = 0
    stress = 0
    next_cover_rest = 0
    collapse_time = 0
    dead_bleed_until = 0
    suppression = 0
    if(worn_shield)
        worn_shield.charge = worn_shield.max_charge
    if(worn_armor)
        worn_armor.points = worn_armor.max_points
    if(worn_helmet)
        worn_helmet.points = worn_helmet.max_points
    if(weapon)
        weapon.is_wrecked = 0
        weapon.heat = 0
    if(IsDown())
        WakeUp()
    else
        // Back on the feet, if a leg was gone.
        ShowOffset()

// Saves from before the night of 26 December know other numbers. Those start unhurt.
/mob/player/LoadRecord(list/record)
    var/list/values = record["values"]
    if(istype(values, /list) && !istype(values["body_max"], /list))
        values -= list("body_health", "body_excess", "lost_parts")
    else if(istype(values, /list) && !istype(values["maimed_parts"], /list))
        // Until the night of 26 December only maimed parts had damage beyond 0.
        var/list/maimed = list()
        var/list/excess = values["body_excess"]
        for(var/part in body_max)
            if(istype(excess, /list) && isnum(excess[part]) && excess[part] > 0)
                maimed += part
        values["maimed_parts"] = maimed
    ..()

// After loading. The file can be old, or changed by someone.
/mob/player/proc/RestoreBody()
    // The numbers are only worth something together with the maximum of that time.
    var/list/old_max = body_max
    body_max = RaceBody(race)
    var/list/factors = list()
    for(var/part in body_max)
        var/most = istype(old_max, /list) ? old_max[part] : 0
        factors[part] = isnum(most) && most > 0 ? body_max[part] / most : 1
    var/list/loaded = body_health
    body_health = body_max.Copy()
    if(istype(loaded, /list))
        for(var/part in body_max)
            if(isnum(loaded[part]))
                body_health[part] = max(0, min(ScaledPoints(loaded[part], factors[part]), body_max[part]))
    loaded = body_excess
    body_excess = list()
    for(var/part in body_max)
        var/excess = istype(loaded, /list) ? loaded[part] : 0
        body_excess[part] = isnum(excess) ? ScaledPoints(excess, factors[part]) : 0
    loaded = maimed_parts
    maimed_parts = list()
    if(istype(loaded, /list))
        for(var/part in body_max)
            if((part in loaded) && body_excess[part] > 0)
                maimed_parts += part
    loaded = lost_parts
    lost_parts = list()
    if(istype(loaded, /list))
        // Only parts that are maimed can be gone.
        for(var/part in body_max)
            if((part in loaded) && IsMaimed(part))
                lost_parts[part] = loaded[part] == "severed" ? "severed" : "disfigured"
    loaded = wounded_parts
    wounded_parts = list()
    if(istype(loaded, /list))
        for(var/part in body_max)
            if((part in loaded) && !IsMaimed(part) && PartShare(part) <= WOUND_CLOSED)
                wounded_parts += part
    loaded = bleeding_parts
    bleeding_parts = list()
    if(istype(loaded, /list))
        for(var/part in body_max)
            if((part in loaded) && HasBadWound(part))
                bleeding_parts += part
    stress = max(0, min(stress, 100))
    // Falls down again, with everything that belongs to it.
    var/old_state = life_state
    life_state = LIFE_AWAKE
    if(old_state == LIFE_DEAD)
        Die()
    else if(old_state == LIFE_OUT)
        KnockOut()
    else
        CheckKnockOut()

// ---- Falling over, with a badly hurt head. Called after every step.

/mob/player/proc/MayTrip()
    if(is_tripped || is_cover_moving || is_ghosting || IsFlat() || PartShare("head") > PART_USELESS)
        return
    if(prob(is_running ? TRIP_CHANCE_RUNNING : TRIP_CHANCE))
        Trip()

/mob/player/proc/Trip()
    is_tripped = 1
    trigger_held = 0
    LeaveCover()
    TipOver()
    ShowToWatchers(FormatChatAction("stumbles and falls over."), src)
    ChatLine("Everything spins, and you fall over.")
    spawn(TRIP_TIME)
        if(is_tripped)
            is_tripped = 0
            ShowOffset()

// ---- Blurred sight. The world gets out of focus, the panels do not.

#define BLUR_SIZE 2

// These two only exist while the sight is blurred.
/obj/vision_plane/blurred_ground
    plane = GROUND_PLANE

/obj/vision_plane/blurred_people
    plane = PEOPLE_PLANE

/client
    var/tmp/is_blurred = 0
    var/tmp/list/blur_planes

// Called by the regular tick, does nothing without a change.
/client/proc/ShowBlur()
    var/mob/player/player = mob
    var/wanted = istype(player) && player.HasBlurredSight() ? 1 : 0
    if(wanted == is_blurred || !vision_planes)
        return
    is_blurred = wanted
    if(wanted)
        blur_planes = list(new /obj/vision_plane/blurred_ground, new /obj/vision_plane/blurred_people)
        screen += blur_planes
        vision_planes += blur_planes
        for(var/obj/vision_plane/part in vision_planes)
            if(part.plane in list(GROUND_PLANE, THINGS_PLANE, PEOPLE_PLANE, EFFECTS_PLANE, BODY_EFFECTS_PLANE))
                part.filters += filter(type = "blur", size = BLUR_SIZE, name = "hurt_head")
        return
    screen -= blur_planes
    vision_planes -= blur_planes
    blur_planes = null
    for(var/obj/vision_plane/part in vision_planes)
        if(part.filters["hurt_head"])
            part.filters -= part.filters["hurt_head"]

// ---- After death

// The body stays where it fell, with everything it wore. Its player starts again.
/mob/player/proc/LeaveBody()
    set name = "Leave Body"
    set category = "Combat"
    if(!client || !IsDead())
        return
    if(client.AskButtons("Leave this body behind? You go back to the title screen and can join again.", "Leave Body", list("Leave", "Stay")) != "Leave")
        return
    if(!client || !IsDead() || !isturf(loc))
        return
    var/mob/player/corpse = new(loc)
    corpse.name = name
    corpse.name_color = name_color
    corpse.description = description
    corpse.about = about
    corpse.body_height = body_height
    corpse.body_width = body_width
    corpse.SetBody(race, sex)
    corpse.SetLooks(looks)
    corpse.dir = dir
    corpse.body_max = body_max.Copy()
    corpse.body_health = body_health.Copy()
    corpse.body_excess = body_excess.Copy()
    corpse.maimed_parts = maimed_parts.Copy()
    corpse.wounded_parts = wounded_parts.Copy()
    corpse.lost_parts = lost_parts.Copy()
    corpse.dead_bleed_until = dead_bleed_until
    corpse.fell_prone = fell_prone
    for(var/obj/item/thing in contents)
        thing.loc = corpse
    corpse.FindWornGear()
    corpse.life_state = LIFE_DEAD
    corpse.density = 0
    corpse.ShowOffset()
    corpse.SightChanged()
    client.skip_intro = 1
    client.LeaveRound()

// ---- Right-click actions on people

/mob/player/ContextActions(mob/player/user)
    var/list/actions = list()
    if(user == src)
        if(weapon)
            actions += "Drop weapon"
        if(worn_armor)
            actions += "Drop armor"
        if(worn_shield)
            actions += "Drop barrier"
    if(length(about))
        actions += "About"
    if(user.CanReach(src) && !IsDead() && IsHurt() && user.FindCarried(/obj/item/medigel))
        actions += "Use medi-gel"
    if(user.client && user.client.HasPower(RANK_ADMIN))
        actions += "Restore"
    return actions

/mob/player/DoContextAction(action, mob/player/user)
    if(action == "Restore")
        if(user.client && user.client.HasPower(RANK_ADMIN))
            Restore()
            user.client.LogAdmin("restored [name]")
        return
    if(action == "About")
        user.ChatLine("About [NameMarkup()]<br>[FormatDescription(about)]")
        return
    if(!user.CanReach(src))
        user.ChatLine("You can't reach that from here.")
        return
    if(action == "Use medi-gel" && user.CheckHand())
        user.UseMedigel(src)
    if(user != src)
        return
    switch(action)
        if("Drop weapon")
            DropThing(weapon)
        if("Drop armor")
            DropThing(worn_armor)
        if("Drop barrier")
            DropThing(worn_shield)
