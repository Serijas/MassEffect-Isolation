// The inventory: slots for worn things, bags with a grid, and the panel at the left.
// Included by Combat.dm.
//
// Everything carried lies in a grid. Everyone has pockets, and every worn bag adds
// its own grid. A thing takes grid_w x grid_h squares and can be turned. A bag keeps
// its contents when it is taken off, dropped or put into another bag.
//
// GearWindow.html shows it all. It only says what the player wants to do, and
// HandleGear() checks everything again. The panel stands beside the map (control
// "leftside" in Interface.dmf), and PlaceGearPanel() makes room for it.
//
// A NEW THING needs grid_w and grid_h. If it can be worn, "fits" lists its slots.
// A NEW BAG needs bag_w and bag_h, too.

#define POCKETS_W 4
#define POCKETS_H 1

// Slot = its name on the panel. GearWindow.html decides where each one is.
/proc/GearSlots()
    var/static/list/slots = list("head" = "Head", "face" = "Face", "armor" = "Armor", "shield" = "Barrier", "outfit" = "Outfit", "backpack" = "Backpack", "sidearm" = "Sidearm", "belt" = "Belt", "primary" = "Primary")
    return slots

/obj/item
    // Size in squares, without being turned.
    var/grid_w = 1
    var/grid_h = 1
    // The slots it can be worn in, with commas: "sidearm,primary". The first is preferred.
    var/fits = ""
    // Where it is worn, or "" while it lies in a bag or on the floor.
    var/worn_slot = ""
    // Its top left square in the bag, counted from 0.
    var/grid_x = 0
    var/grid_y = 0
    var/is_turned = 0

/obj/item/SavedVars()
    return ..() + list("worn_slot", "grid_x", "grid_y", "is_turned")

/obj/item/Restored()
    ..()
    // The crate below it may come back later.
    spawn(1)
        if(isturf(loc))
            LandOn(loc)

// Its name in the middle of a sentence. Models of guns keep their capital letter.
/obj/item/proc/NameInText()
    return lowertext(name)

/obj/item/proc/WithArticle()
    var/text = NameInText()
    return "[findtext("aeiou", copytext(text, 1, 2)) ? "an" : "a"] [text]"

/obj/item/proc/FitsSlot(slot)
    return length(slot) && (slot in splittext(fits, ","))

// ---- Bags. Bags.dmi holds draft pictures. Outfits are bags too, see Outfits.dm.

/obj/item/bag
    name = "Bag"
    desc = "Room for more things."
    icon = 'Bags.dmi'
    var/bag_w = 4
    var/bag_h = 2

/obj/item/bag/backpack
    name = "Backpack"
    desc = "A field pack with room for larger things."
    icon_state = "backpack"
    fits = "backpack"
    grid_w = 3
    grid_h = 3
    bag_w = 8
    bag_h = 4

/obj/item/bag/belt
    name = "Belt pouches"
    desc = "Four small pouches on a belt."
    icon_state = "belt"
    fits = "belt"
    grid_w = 2
    bag_w = 4
    bag_h = 1

// ---- The grid of a bag, or the pockets of a character

/atom/movable/proc/GridSize()
    return null

/mob/player/GridSize()
    return list(POCKETS_W, POCKETS_H)

/obj/item/bag/GridSize()
    return list(bag_w, bag_h)

// Everything that lies in the grid.
/atom/movable/proc/ThingsInside()
    . = list()
    for(var/obj/item/thing in contents)
        if(!thing.worn_slot)
            . += thing

// Is there room for it at this square? The thing itself is never in its own way.
/atom/movable/proc/HasRoom(obj/item/thing, at_x, at_y, turned)
    var/list/size = GridSize()
    var/w = turned ? thing.grid_h : thing.grid_w
    var/h = turned ? thing.grid_w : thing.grid_h
    if(!size || at_x < 0 || at_y < 0 || at_x + w > size[1] || at_y + h > size[2])
        return 0
    for(var/obj/item/other in ThingsInside())
        if(other == thing)
            continue
        var/other_w = other.is_turned ? other.grid_h : other.grid_w
        var/other_h = other.is_turned ? other.grid_w : other.grid_h
        if(at_x < other.grid_x + other_w && other.grid_x < at_x + w && at_y < other.grid_y + other_h && other.grid_y < at_y + h)
            return 0
    return 1

// Puts it at this square. Returns 0 if it does not fit.
/atom/movable/proc/PutInside(obj/item/thing, at_x, at_y, turned)
    if(!HasRoom(thing, at_x, at_y, turned))
        return 0
    thing.grid_x = at_x
    thing.grid_y = at_y
    thing.is_turned = turned ? 1 : 0
    thing.worn_slot = ""
    thing.pixel_x = 0
    thing.pixel_y = 0
    thing.loc = src
    return 1

// Puts it at the first free place, turned if it has to be.
/atom/movable/proc/PutAnywhere(obj/item/thing)
    var/list/size = GridSize()
    for(var/turned in list(thing.is_turned, !thing.is_turned))
        for(var/at_y in 0 to size[2] - 1)
            for(var/at_x in 0 to size[1] - 1)
                if(PutInside(thing, at_x, at_y, turned))
                    return 1
    return 0

// ---- What a character wears and carries

/mob/player/proc/Worn(slot)
    for(var/obj/item/thing in contents)
        if(thing.worn_slot == slot)
            return thing
    return null

// The pockets and every worn bag.
/mob/player/proc/Bags()
    . = list(src)
    for(var/slot in list("outfit", "belt", "backpack"))
        var/obj/item/bag/bag = Worn(slot)
        if(istype(bag))
            . += bag

// Everything within reach of the hands. What is in a bag inside a bag is not.
/mob/player/proc/CarriedThings()
    . = list()
    for(var/atom/movable/bag in Bags())
        . += bag.ThingsInside()

/mob/player/proc/FindCarried(path)
    for(var/obj/item/thing in CarriedThings())
        if(istype(thing, path))
            return thing
    return null

// Into the first bag with room. Returns 0 if there is none.
/mob/player/proc/Stow(obj/item/thing)
    for(var/atom/movable/bag in Bags())
        if(bag != thing && bag.PutAnywhere(thing))
            return 1
    return 0

/mob/player/proc/DropThing(obj/item/thing)
    if(!thing)
        return
    thing.LandOn(loc)
    RefreshGear()

// Without a slot, the first free one that fits. What was worn there goes into a bag,
// or to the floor if there is no room.
/mob/player/proc/Wear(obj/item/thing, slot)
    if(!slot)
        for(var/one in splittext(thing.fits, ","))
            if(!slot || (Worn(slot) && !Worn(one)))
                slot = one
    if(!thing.FitsSlot(slot))
        return 0
    var/obj/item/old = Worn(slot)
    if(old == thing)
        return 1
    if(old)
        old.worn_slot = ""
    thing.pixel_x = 0
    thing.pixel_y = 0
    thing.worn_slot = slot
    thing.loc = src
    if(old && !Stow(old))
        DropThing(old)
    if(istype(thing, /obj/item/weapon))
        // It stays holstered until it is drawn on purpose. A gun in the hand stays there,
        // unless this one takes its place.
        if(!is_drawn || !weapon || weapon == thing || weapon == old)
            weapon = thing
            is_drawn = 0
            trigger_held = 0
    else if(istype(thing, /obj/item/shield))
        // Starts to charge now, so nobody swaps shields in a fight.
        var/obj/item/shield/shield = thing
        shield.next_charge = world.time + shield.charge_pause
        ShieldPutOn()
    RefreshGear()
    return 1

// Finds out again what is in use, after anything has moved.
/mob/player/proc/RefreshGear()
    var/obj/item/shield/old_shield = worn_shield
    worn_armor = Worn("armor")
    worn_shield = Worn("shield")
    var/obj/item/head_thing = Worn("head")
    worn_helmet = istype(head_thing, /obj/item/armor/helmet) ? head_thing : null
    ShowClothes()
    // Its charge is gone without someone to protect.
    if(old_shield && old_shield != worn_shield)
        old_shield.charge = 0
    if(!weapon || weapon.loc != src || !weapon.worn_slot)
        trigger_held = 0
        // The other gun does not jump into the hand.
        is_drawn = 0
        weapon = Worn("primary") || Worn("sidearm")
    if(client)
        client.UpdateReticle()
        client.SendGear()

// After loading: everything is inside the character again. Things from older saves
// have no place in the grid yet, so they are worn if possible, or put anywhere.
/mob/player/proc/FindWornGear()
    weapon = null
    worn_armor = null
    worn_helmet = null
    worn_shield = null
    var/list/placed = list()
    var/list/homeless = list()
    for(var/obj/item/thing in contents)
        if(thing.worn_slot)
            continue
        var/is_free = HasRoom(thing, thing.grid_x, thing.grid_y, thing.is_turned)
        if(is_free)
            placed += thing
        else
            homeless += thing
    for(var/obj/item/thing in homeless)
        // Out of the way of the others until it has a place.
        thing.loc = null
    for(var/obj/item/thing in homeless)
        if(placed.Find(thing))
            continue
        // Without a comma it is all of the text.
        var/slot = copytext(thing.fits, 1, findtext(thing.fits, ","))
        if(length(slot) && !Worn(slot))
            thing.worn_slot = slot
            thing.loc = src
        else if(!Stow(thing))
            thing.LandOn(loc)
    RefreshGear()

// ---- Changing the gun in the hands

/mob/player/proc/TakeGun(slot)
    var/obj/item/weapon/gun = Worn(slot)
    if(istype(gun) && !(gun == weapon && is_drawn))
        DrawGun(gun)

/mob/player/verb/PrimaryWeapon()
    set name = "Primary Weapon"
    set category = "Combat"
    TakeGun("primary")

/mob/player/verb/SidearmWeapon()
    set name = "Sidearm"
    set category = "Combat"
    TakeGun("sidearm")

// ---- What can be done with a thing on the panel

/mob/player/proc/GearActions(obj/item/thing)
    . = list()
    if(thing.worn_slot)
        if(istype(thing, /obj/item/weapon))
            . += thing == weapon && is_drawn ? "Holster" : "Take in hand"
        . += "Take off"
    else if(thing.fits)
        . += "Equip"
    else if(istype(thing, /obj/item/medigel) || istype(thing, /obj/item/repair_kit))
        . += "Use"
    . += "Look at"
    . += "Drop"

/mob/player/proc/DoGearAction(obj/item/thing, action)
    if(!(action in GearActions(thing)))
        return
    if(action == "Look at")
        LookAtThing(thing)
        return
    if(!CanAct())
        return
    switch(action)
        if("Take in hand")
            TakeGun(thing.worn_slot)
        if("Holster")
            HolsterGun()
        if("Take off")
            TakeOffIntoBag(thing)
        if("Equip")
            Wear(thing)
        if("Use")
            if(istype(thing, /obj/item/medigel))
                TreatYourself()
            else
                RepairGear()
        if("Drop")
            DropThing(thing)
            ShowToWatchers(FormatChatAction("drops [thing.WithArticle()]."))

/mob/player/proc/LookAtThing(obj/item/thing)
    ChatLine("<b>[html_encode(thing.name)]</b>: [thing.LookText()]")

/mob/player/proc/TakeOffIntoBag(obj/item/thing)
    var/old_slot = thing.worn_slot
    // So a bag does not count as a place for itself.
    thing.worn_slot = ""
    if(!Stow(thing))
        thing.worn_slot = old_slot
        ChatLine("You have no room for the [html_encode(thing.NameInText())].")
    RefreshGear()

// Into a bag at a certain square.
/mob/player/proc/MoveThing(obj/item/thing, atom/movable/bag, at_x, at_y, turned)
    if(!CanAct() || bag == thing || !(bag in Bags()))
        return
    var/old_slot = thing.worn_slot
    if(!bag.PutInside(thing, at_x, at_y, turned))
        thing.worn_slot = old_slot
    RefreshGear()

// ---- Where to aim

// Zone = its name. Left and right are those of the target.
/proc/AimZones()
    var/static/list/zones = list("head" = "Head", "torso" = "Chest", "stomach" = "Stomach", "left_arm" = "Left arm", "right_arm" = "Right arm", "left_leg" = "Left leg", "right_leg" = "Right leg")
    return zones

/mob/player
    // What this character aims at.
    var/tmp/aim_zone = "torso"
    // Where the last shot hit. Every shot hits the zone that was aimed at, and
    // Health.dm says what happens to that part.
    var/tmp/last_hit_zone

/mob/player/proc/SetAimZone(zone)
    if(zone in AimZones())
        aim_zone = zone
        if(client)
            client.SendGear()

// ---- The panel

/client
    // Remembered per player, see SaveInterfacePreferences().
    var/tmp/gear_open = 1
    var/tmp/gear_ready = 0
    // How wide the page wants to be, open and closed, in pixels of the window.
    var/tmp/gear_wide = 360
    var/tmp/gear_slim = 64
    // What was sent last, so the page only hears about changes.
    var/tmp/gear_sent
    var/tmp/vitals_sent
    var/tmp/list/gear_pictures

/client/verb/ToggleInventory()
    set name = "Inventory"
    set category = "Combat"
    if(!istype(mob, /mob/player))
        return
    gear_open = !gear_open
    SaveInterfacePreferences()
    ShowGearPanel()

// Beside the map while the player has a body, away on the title screen.
/client/proc/ShowGearPanel()
    if(gear_ready)
        src << output(gear_open ? "1" : "0", "gearbrowser:setOpen")
        SendGear()
        SendVitals()
    PlaceGearPanel()

/client/proc/GearPageReady()
    gear_ready = 1
    // The page before this one may have been dragging something.
    HideCarried()
    gear_sent = null
    vitals_sent = null
    SendTheme("gearbrowser")
    ShowGearPanel()

/client/proc/HandleGear(list/fields)
    var/mob/player/player = mob
    if(fields["gear"] == "width")
        var/wide = text2num(fields["wide"])
        var/slim = text2num(fields["slim"])
        if(isnum(wide) && isnum(slim) && wide >= 200 && wide <= 1600 && slim >= 30 && slim <= 400)
            gear_wide = round(wide)
            gear_slim = round(slim)
            PlaceGearPanel()
        return
    // The page needs the keyboard while it drags.
    if(fields["gear"] == "carry")
        ShowCarried(fields)
        return
    // The page never keeps the keyboard.
    CloseChatLine()
    if(!istype(player))
        return
    switch(fields["gear"])
        if("toggle")
            ToggleInventory()
            return
        if("zone")
            player.SetAimZone(fields["zone"])
            return
        if("take")
            TakeLifted(fields)
            return
    var/obj/item/thing = locate(fields["item"])
    if(!istype(thing) || !(thing in player.contents + player.CarriedThings()))
        // It is gone already, so the page shows something old.
        SendGear(1)
        return
    switch(fields["gear"])
        if("drop")
            var/mouse_x = text2num(fields["x"])
            var/mouse_y = text2num(fields["y"])
            if(isnum(mouse_x) && isnum(mouse_y))
                PutAtMouse(thing, mouse_x, mouse_y)
        if("do")
            player.DoGearAction(thing, fields["action"])
        if("wear")
            if(player.CanAct())
                player.Wear(thing, fields["slot"])
        if("move")
            var/atom/movable/bag = fields["bag"] == "pockets" ? player : locate(fields["bag"])
            var/at_x = text2num(fields["x"])
            var/at_y = text2num(fields["y"])
            if(istype(bag) && isnum(at_x) && isnum(at_y))
                player.MoveThing(thing, bag, round(at_x), round(at_y), text2num(fields["turned"]))
    // Also after a refusal, so the page puts the thing back.
    SendGear(1)

// One picture without its empty edge: list(file name, width, height).
/proc/GearPicture(picture_file, state)
    var/static/list/known = list()
    var/id = "[picture_file] [state]"
    if(known[id])
        return known[id]
    var/icon/picture = icon(picture_file, state, SOUTH, 1, 0)
    var/left = picture.Width()
    var/bottom = picture.Height()
    var/right = 1
    var/top = 1
    for(var/at_x in 1 to picture.Width())
        for(var/at_y in 1 to picture.Height())
            if(picture.GetPixel(at_x, at_y))
                left = min(left, at_x)
                right = max(right, at_x)
                bottom = min(bottom, at_y)
                top = max(top, at_y)
    if(right >= left && top >= bottom)
        picture.Crop(left, bottom, right, top)
    var/file = fcopy_rsc(picture)
    known[id] = list("gear_[state]_[copytext(md5(file), 1, 9)].png", picture.Width(), picture.Height(), file)
    return known[id]

/obj/item/proc/PanelPicture()
    // Without the glow of a hot one.
    return GearPicture(icon, istype(src, /obj/item/thermal_clip) ? "clip" : icon_state)

/mob/player/proc/GearRecord(obj/item/thing)
    if(!thing)
        return null
    var/is_hot = 0
    if(istype(thing, /obj/item/thermal_clip))
        var/obj/item/thermal_clip/clip = thing
        is_hot = clip.IsOverheated()
    var/list/picture = thing.PanelPicture()
    return list("id" = "\ref[thing]", "name" = thing.name, "picture" = picture[1], "pw" = picture[2], "ph" = picture[3],
        "w" = thing.grid_w, "h" = thing.grid_h, "x" = thing.grid_x, "y" = thing.grid_y, "turned" = thing.is_turned,
        "fits" = splittext(thing.fits, ","), "hot" = is_hot, "actions" = GearActions(thing))

// The gun, and what is being used right now.
/mob/player/proc/ThingsInHand()
    . = list()
    if(weapon && is_drawn && CanLift(weapon))
        . += "\ref[weapon]"
    if(used_thing)
        . += "\ref[used_thing]"

// Everything the page shows of the inventory.
/mob/player/proc/GearData()
    var/list/slots = list()
    for(var/slot in GearSlots())
        slots[slot] = GearRecord(Worn(slot))
    var/list/bags = list()
    for(var/atom/movable/bag in Bags())
        var/list/things = list()
        for(var/obj/item/thing in bag.ThingsInside())
            things[++things.len] = GearRecord(thing)
        var/list/size = bag.GridSize()
        bags[++bags.len] = list("id" = bag == src ? "pockets" : "\ref[bag]", "name" = bag == src ? "Pockets" : bag.name, "w" = size[1], "h" = size[2], "things" = things)
    return json_encode(list("names" = GearSlots(), "slots" = slots, "bags" = bags, "held" = ThingsInHand(), "zone" = aim_zone, "zones" = AimZones()))

// Before the page is told of it.
/client/proc/SendPicture(obj/item/thing)
    var/list/picture = thing.PanelPicture()
    if(!gear_pictures)
        gear_pictures = list()
    if(!(picture[1] in gear_pictures))
        gear_pictures += picture[1]
        src << browse_rsc(picture[4], picture[1])

/client/proc/SendGear(is_forced)
    var/mob/player/player = mob
    if(!gear_ready || !istype(player))
        return
    var/data = player.GearData()
    if(data == gear_sent && !is_forced)
        return
    gear_sent = data
    for(var/obj/item/thing in player.contents + player.CarriedThings())
        SendPicture(thing)
    src << output(list2params(list(data)), "gearbrowser:setGear")

// Health, the gun, and what the character is doing.
/mob/player/proc/VitalsData()
    var/obj/item/weapon/gun = weapon
    var/state = IsDead() ? "Dead" : collapse_time && IsBleedingOut() ? "Cardiac arrest" : IsDown() ? "Knocked out" : collapse_time ? "Collapsing" : is_tripped ? "On the floor" : ""
    if(!state)
        if(IsPinned())
            state = "Pinned down"
        else if(work)
            state = work
        else if(gun && world.time < gun.overheated_until)
            state = "Overheated"
        else if(cover_dir)
            state = is_peeking ? "Peeking" : "Dug in"
        else if(suppression >= 30)
            state = "Suppressed"
        else
            state = bleeding_parts.len ? "Bleeding" : wounded_parts.len ? "Wounded" : PartShare(LowestPart()) < PART_HURT ? "Hurt" : "Stable"
    // Percent of every part. Never 0 while there is something left.
    var/list/parts = list()
    for(var/part in body_health)
        parts[part] = IsLost(part) ? lost_parts[part] : IsMaimed(part) ? "maimed" : round(PartShare(part) * 100, 1)
    // 2 for a part that bleeds, 1 for a wounded or maimed one that does not.
    var/list/wounds = list()
    for(var/part in body_health)
        if(part in bleeding_parts)
            wounds[part] = 2
        else if(HasBadWound(part) && !IsLost(part))
            wounds[part] = 1
    var/list/data = list("state" = lowertext(state), "down" = IsDown(),
        "health" = TotalHealth(), "max_health" = MaxHealth(),
        "stress" = round(stress, 1), "dead" = IsDead(), "parts" = parts,
        "wounds" = wounds)
    if(worn_shield)
        data["shield"] = round(worn_shield.charge, 1)
        data["max_shield"] = worn_shield.max_charge
    if(worn_armor)
        data["armor"] = round(worn_armor.points, 1)
        data["max_armor"] = worn_armor.max_points
    if(worn_helmet)
        data["helmet"] = round(worn_helmet.points, 1)
        data["max_helmet"] = worn_helmet.max_points
    if(gun)
        var/list/picture = gun.PanelPicture()
        var/cool = 0
        var/hot = 0
        for(var/obj/item/thermal_clip/clip in CarriedThings())
            if(clip.IsOverheated())
                hot++
            else
                cool++
        var/is_clip_hot = gun.clip && gun.clip.IsOverheated()
        // Lights up as soon as the gun is being drawn.
        var/is_lit = CanLift(gun) && (is_drawn || work == "DRAWING")
        var/trouble = gun.is_wrecked ? "Wrecked" : !CanLift(gun) ? "Arm too badly hurt" : !gun.clip ? "No thermal clip" : is_clip_hot ? "Clip overheated" : world.time < gun.overheated_until ? "Locked" : ""
        var/place = work == "DRAWING" ? "Drawing" : work == "HOLSTERING" ? "Holstering" : is_drawn ? "In hand" : "Holstered"
        data["gun"] = list("name" = gun.name, "picture" = picture[1], "pw" = picture[2], "ph" = picture[3],
            "state" = !trouble ? place : is_drawn ? trouble : "[place], [lowertext(trouble)]",
            "is_bad" = !gun.IsProtected() || gun.is_wrecked || !CanLift(gun), "is_lit" = is_lit, "draw_time" = gun.draw_time, "heat" = gun.HeatShown(), "is_cooling" = !!gun.IsSinking(), "max_heat" = gun.max_heat,
            "clip" = gun.clip ? gun.clip.heat : null, "max_clip" = CLIP_MAX_HEAT, "danger" = gun.Danger(), "damage" = gun.pellets * gun.burst > 1 ? "[gun.damage] x [gun.pellets * gun.burst]" : "[gun.damage]",
            "fire" = gun.is_automatic ? "Auto" : gun.burst > 1 ? "Burst" : "Single", "spread" = "[round(gun.SpreadNow(src), 1)]\u00B0", "cool" = cool, "hot" = hot)
    return json_encode(data)

// Called by the regular tick.
/client/proc/SendVitals()
    var/mob/player/player = mob
    if(!gear_ready || !istype(player))
        return
    var/text = player.VitalsData()
    if(text == vitals_sent)
        return
    vitals_sent = text
    src << output(list2params(list(text)), "gearbrowser:setVitals")
