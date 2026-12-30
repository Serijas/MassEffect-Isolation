// Things to wear and carry. Included by Combat.dm.
//
// Slots, bags and the panel are in Inventory.dm. Things lie on a tile, and a left click, the
// right-click menu or the window Search takes them, see Pickup.dm. Gear.dmi holds draft pictures.
//
// A new model only needs a new type with its own numbers, like the ones below.

#define MEDIGEL_TIME 25
#define REPAIR_TIME 80

/obj/item
    icon = 'Gear.dmi'
    mouse_over_pointer = MOUSE_ACTIVE_POINTER
    // What the menu calls putting it on, for things that can be worn.
    var/take_action = "Wear"

/obj/item/ContextActions(mob/player/user)
    if(!isturf(loc) || !user.CanReach(src))
        return list()
    return fits ? list(take_action, "Take") : list("Take")

/obj/item/DoContextAction(action, mob/player/user)
    if(action == "Take")
        user.PickUp(src)
    else if(action == take_action && user.MayPickUp(src) && user.Wear(src))
        user.ShowToWatchers(user.FormatChatAction("picks up [WithArticle()]."))

// ---- In use. Inventory.dm decides what is worn.

/mob/player
    // The gun that is used, from the slot Primary or Sidearm. It is only in the hands while
    // is_drawn is set, see Weapons.dm.
    var/tmp/obj/item/weapon/weapon
    var/tmp/obj/item/armor/worn_armor
    // Only if it protects. A cap is not a helmet.
    var/tmp/obj/item/armor/helmet/worn_helmet
    var/tmp/obj/item/shield/worn_shield

// ---- Shields

/obj/item/shield
    name = "Kinetic barrier"
    desc = "A generator for a kinetic barrier. It stops fast objects until it runs out of power, and recharges by itself."
    icon_state = "shield"
    fits = "shield"
    grid_w = 2
    var/max_charge = 60
    var/charge = 60
    // How long nothing may hit it before it recharges, and how much per second.
    var/charge_pause = 110
    var/charge_speed = 15
    // From here on the time counts for the next points.
    var/tmp/next_charge = 0
    // From the first point it gets back until it is full or hit again.
    var/tmp/is_charging = 0

/obj/item/shield/SavedVars()
    return ..() + list("charge")

/obj/item/shield/Restored()
    ..()
    charge = round(charge, 1)
    next_charge = world.time

/obj/item/shield/light
    name = "Light kinetic barrier"
    max_charge = 40
    charge = 40
    charge_pause = 90
    charge_speed = 20

/obj/item/shield/standard
    name = "Standard kinetic barrier"
    max_charge = 75
    charge = 75

/obj/item/shield/heavy
    name = "Heavy kinetic barrier"
    max_charge = 120
    charge = 120
    charge_pause = 140
    charge_speed = 12

// Returns the damage that is left. The spots and is_critical are only for the effects, see
// ShieldEffects.dm.
/obj/item/shield/proc/Absorb(amount, mob/player/wearer, list/spots, is_critical = 0)
    next_charge = world.time + charge_pause
    is_charging = 0
    if(charge <= 0)
        return amount
    var/taken = min(charge, amount)
    charge -= taken
    // Only at 0 it is down.
    wearer.ShieldStruck(amount, -round(-100 * charge / max_charge), spots, is_critical)
    return amount - taken

/obj/item/shield/proc/Recharge(mob/player/wearer)
    if(charge >= max_charge || wearer.IsDown())
        next_charge = max(next_charge, world.time)
        is_charging = 0
        return
    // Only whole points. The rest of the time counts for the next one.
    var/gained = round((world.time - next_charge) * charge_speed / 10)
    if(gained < 1)
        return
    charge = min(max_charge, charge + gained)
    next_charge += gained * 10 / charge_speed
    if(!is_charging)
        is_charging = 1
        wearer.ShieldCharges()

// ---- Armor. This is only what all armor does. The pieces with their names, points and prices
// are listed in Armor.dm.

/obj/item/armor
    icon = 'Clothes.dmi'
    name = "Armor"
    desc = "Plates that take the worst out of a hit. Once they are broken, only a repair helps."
    icon_state = "armor_medium"
    fits = "armor"
    grid_w = 2
    grid_h = 2
    var/max_points = 60
    var/points = 60
    // What its wearer reads when the last points are gone.
    var/broken_name = "armor"

/obj/item/armor/SavedVars()
    return ..() + list("points")

/obj/item/armor/Restored()
    ..()
    points = round(points, 1)

// Helmets take hits on the head and nothing else, before the armor does (Serijas wants head
// armor beside the caps that only look good). They lose points and break like armor.
/obj/item/armor/helmet
    name = "Helmet"
    desc = "It takes the worst out of a hit on the head. Once it is broken, only a repair helps."
    icon_state = "helmet_medium"
    fits = "head"
    max_points = 25
    points = 25
    broken_name = "helmet"

// The armor loses only a share of the damage, and the rest of it is gone. What the
// last points can't stop goes on in full. Returns the damage that is left.
/obj/item/armor/proc/Absorb(amount, armor_share, mob/player/wearer)
    if(points <= 0 || amount <= 0)
        return amount
    var/stopped = min(amount, round(points / armor_share, 1))
    points = max(0, points - max(1, round(stopped * armor_share, 1)))
    if(points <= 0)
        wearer.ChatLine("<b>Your [broken_name] breaks.</b>")
    return max(0, amount - stopped)

// ---- Things to use

/obj/item/medigel
    name = "Medi-gel"
    desc = "One dose of medi-gel. It stops all bleeding, closes the worst wounds first, and can wake up someone who is knocked out. It can't heal maimed parts."
    icon_state = "medigel"
    var/healing = 40

/mob/player/proc/UseMedigel(mob/player/patient)
    if(!FindCarried(/obj/item/medigel) || work)
        return
    if(patient != src)
        ShowToWatchers("[NameMarkup()] begins to treat [patient.NameMarkup()].")
    if(!DoWork("MEDI-GEL", MEDIGEL_TIME, 0, FindCarried(/obj/item/medigel)) || !patient || !CanReach(patient))
        return
    var/obj/item/medigel/dose = FindCarried(/obj/item/medigel)
    if(!dose || patient.IsDead())
        return
    patient.Heal(dose.healing)
    del(dose)

/mob/player/verb/TreatYourself()
    set name = "Use Medi-gel"
    set category = "Combat"
    if(!CanAct() || !CheckHand())
        return
    if(!FindCarried(/obj/item/medigel))
        ChatLine("You have no medi-gel.")
    else if(!IsHurt())
        ChatLine("There is nothing that medi-gel could heal.")
    else
        UseMedigel(src)

/obj/item/repair_kit
    name = "Repair kit"
    desc = "Plates, sealant and tools for one repair, of armor and helmet together or of a wrecked weapon."
    icon_state = "repair_kit"
    grid_w = 2
    grid_h = 2

/mob/player/verb/RepairGear()
    set name = "Repair Gear"
    set category = "Combat"
    if(!CanAct() || work || !CheckHand())
        return
    if(!FindCarried(/obj/item/repair_kit))
        ChatLine("You need a repair kit.")
        return
    // A gun that does not shoot is more urgent.
    var/obj/item/thing
    if(weapon && weapon.is_wrecked)
        thing = weapon
    else if(worn_armor && worn_armor.points < worn_armor.max_points)
        thing = worn_armor
    else if(worn_helmet && worn_helmet.points < worn_helmet.max_points)
        thing = worn_helmet
    else
        ChatLine("Nothing you wear needs a repair.")
        return
    if(!DoWork("REPAIR", REPAIR_TIME, 0, FindCarried(/obj/item/repair_kit)) || !thing || thing.loc != src || !thing.worn_slot)
        return
    var/obj/item/repair_kit/kit = FindCarried(/obj/item/repair_kit)
    if(!kit)
        return
    del(kit)
    if(thing == weapon)
        weapon.is_wrecked = 0
        weapon.heat = 0
    else
        if(worn_armor)
            worn_armor.points = worn_armor.max_points
        if(worn_helmet)
            worn_helmet.points = worn_helmet.max_points
    ChatLine("Your [html_encode(thing.NameInText())] is repaired.")
