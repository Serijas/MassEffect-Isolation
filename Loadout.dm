// The tabs Outfitter and Loadout in BodyWindow.html: what a character brings into a round.
// Included by Combat.dm, because it needs the numbers of the bags.
//
//   Outfitter   one outfit, one thing for the face and one for the head, all of it free
//   Loadout     armor, weapons and equipment for the next round, each piece paid with
//               Competency or with credits, whatever the player prefers
//
// The character wears the outfit of its background. Everything from here lies in its inventory
// when it joins (Serijas), so it has to fit into that outfit and the pockets. Who brings a
// weapon gets two thermal clips in the pockets for free.
//
// The page only sends what the player wants. Buy() and KeepWardrobe() decide, with the same
// rules as the page. The plans are paid in PayForRound() and are gone then, like bought credits.
// What the Outfitter gives stays chosen for the next round.

// What one Competency is worth for a whole number of credits. As good as the larger offer
// in CreditOffers().
#define CREDITS_PER_COMPETENCY 40
#define FREE_CLIPS 2
// Of one thing and one way to pay.
#define MAX_OF_ONE 16

// Slot = what can be chosen for it: everything in Outfits.dm with in_outfitter = 1.
/proc/OutfitterGoods()
    var/static/list/goods
    if(!goods)
        goods = list("outfit" = list(), "face" = list(), "head" = list())
        for(var/path in typesof(/obj/item/bag/outfit) + typesof(/obj/item/clothing))
            var/obj/item/thing = path
            if(initial(thing.in_outfitter) && (initial(thing.fits) in goods))
                goods[initial(thing.fits)] += path
    return goods

// Block = list(thing = its price in credits). Armor and helmets have their prices in Armor.dm,
// everything else has it here. A new line appears in the creator by itself.
/proc/LoadoutGoods()
    var/static/list/goods
    if(!goods)
        var/list/helmets = typesof(/obj/item/armor/helmet)
        goods = list(
            "Armor" = PricedGoods(typesof(/obj/item/armor) - helmets),
            "Head armor" = PricedGoods(helmets),
            "Sidearms" = list(
                /obj/item/weapon/pistol/predator = 400,
                /obj/item/weapon/pistol/carnifex = 600),
            "Primary weapons" = list(
                /obj/item/weapon/rifle/avenger = 1000,
                /obj/item/weapon/rifle/mattock = 1200,
                /obj/item/weapon/shotgun/katana = 1000,
                /obj/item/weapon/shotgun/claymore = 1300,
                /obj/item/weapon/sniper/mantis = 1400,
                /obj/item/weapon/sniper/incisor = 1300),
            "Shields" = list(
                /obj/item/shield/light = 500,
                /obj/item/shield/standard = 700,
                /obj/item/shield/heavy = 1200),
            "Utilities" = list(
                /obj/item/medigel = 150,
                /obj/item/thermal_clip = 100,
                /obj/item/repair_kit = 250,
                /obj/item/bag/belt = 150))
        for(var/block in goods.Copy())
            if(!length(goods[block]))
                goods -= block
    return goods

/proc/PricedGoods(list/paths)
    . = list()
    for(var/path in paths)
        var/obj/item/thing = path
        if(initial(thing.price))
            .[path] = initial(thing.price)

/proc/CompetencyPrice(credits)
    return max(1, round(credits / CREDITS_PER_COMPETENCY, 1))

// The name by which pages and saved characters know a thing: the last part of its type, with
// the one before it where that alone is not enough, such as "helmet/light".
/proc/GoodsId(path)
    var/list/parts = splittext("[path]", "/")
    return "[parts[parts.len - 1]]/[parts[parts.len]]"

// Id = type, for everything in both tabs.
/proc/GoodsPaths()
    var/static/list/paths
    if(!paths)
        paths = list()
        for(var/list/goods in list(OutfitterGoods(), LoadoutGoods()))
            for(var/block in goods)
                for(var/path in goods[block])
                    paths[GoodsId(path)] = path
    return paths

/proc/LoadoutPrice(path)
    var/list/goods = LoadoutGoods()
    for(var/block in goods)
        var/list/prices = goods[block]
        if(path in prices)
            return prices[path]
    return 0

// ---- What a character has chosen

/datum/character
    // Slot = id, see OutfitterGoods().
    var/list/outfitter = list()
    // Id = list(how many with Competency, how many with credits).
    var/list/loadout = list()

/datum/character/proc/LoadoutCompetency()
    . = 0
    var/list/paths = GoodsPaths()
    for(var/id in loadout)
        . += loadout[id][1] * CompetencyPrice(LoadoutPrice(paths[id]))

/datum/character/proc/LoadoutCredits()
    . = 0
    var/list/paths = GoodsPaths()
    for(var/id in loadout)
        . += loadout[id][2] * LoadoutPrice(paths[id])

/datum/character/proc/StartCredits()
    return start_credits ? text2num(start_credits) : 0

// Takes over what the page or a file wants, one piece after the other: only what exists, what
// can be paid and what fits into the inventory. Returns the Competency that is left.
/datum/character/proc/KeepWardrobe(list/wanted_outfitter, list/wanted_loadout, left)
    var/credits = credits_before + StartCredits()
    var/list/paths = GoodsPaths()
    outfitter = list()
    loadout = list()
    var/list/goods = OutfitterGoods()
    if(istype(wanted_outfitter, /list))
        for(var/slot in goods)
            var/id = wanted_outfitter[slot]
            // Not without a picture for this body.
            if(istext(id) && (paths[id] in goods[slot]) && IsDrawnFor(paths[id], race, sex))
                outfitter[slot] = id
    if(!istype(wanted_loadout, /list))
        return left
    goods = LoadoutGoods()
    for(var/block in goods)
        for(var/path in goods[block])
            var/id = GoodsId(path)
            var/list/wanted = wanted_loadout[id]
            if(!istype(wanted, /list) || wanted.len != 2)
                continue
            var/price = LoadoutPrice(path)
            for(var/i in 1 to WantedNumber(wanted[1], MAX_OF_ONE))
                if(CompetencyPrice(price) > left || !AddOne(id, 1))
                    break
                left -= CompetencyPrice(price)
            for(var/i in 1 to WantedNumber(wanted[2], MAX_OF_ONE))
                if(price > credits || !AddOne(id, 2))
                    break
                credits -= price
    return left

/proc/IsDrawnFor(path, race, sex)
    var/obj/item/thing = path
    return !!WornState(initial(thing.icon_state), race, sex)

// One more of a thing. Returns 0 and changes nothing if there is no room for it.
/datum/character/proc/AddOne(id, way)
    if(!loadout[id])
        loadout[id] = list(0, 0)
    loadout[id][way]++
    if(Packing())
        return 1
    loadout[id][way]--
    if(loadout[id][1] + loadout[id][2] <= 0)
        loadout -= id
    return 0

// ---- The inventory at the start

// Finds a place for everything that was chosen: a list of list(type, is_in_outfit, x, y, turned,
// is_free), or null if it does not fit. The free clips come first, then the largest things.
// packed() in BodyWindow.html does exactly the same.
/datum/character/proc/Packing()
    var/list/paths = GoodsPaths()
    var/list/things = list()
    var/has_weapon = 0
    for(var/slot in outfitter)
        things += list(list(paths[outfitter[slot]], 1))
    for(var/id in loadout)
        var/path = paths[id]
        if(ispath(path, /obj/item/weapon))
            has_weapon = 1
        for(var/i in 1 to loadout[id][1] + loadout[id][2])
            things += list(list(path, 0))
    var/list/bags = list(EmptyGrid(OUTFIT_W, OUTFIT_H), EmptyGrid(POCKETS_W, POCKETS_H))
    . = list()
    if(has_weapon)
        for(var/i in 1 to FREE_CLIPS)
            . += list(PackOne(/obj/item/thermal_clip, 0, list(null, bags[2])))
    for(var/size in list(10, 8, 6, 4, 3, 2, 1))
        for(var/list/thing in things)
            var/obj/item/path = thing[1]
            if(initial(path.grid_w) * initial(path.grid_h) != size)
                continue
            var/list/place = PackOne(path, thing[2], bags)
            if(!place)
                return null
            . += list(place)

/proc/EmptyGrid(wide, high)
    var/list/rows = list()
    for(var/y in 1 to high)
        var/list/row = new /list(wide)
        rows += list(row)
    return rows

/proc/PackOne(path, is_free, list/bags)
    var/obj/item/thing = path
    for(var/number in 1 to bags.len)
        var/list/rows = bags[number]
        if(!rows)
            continue
        for(var/turned in 0 to 1)
            var/w = turned ? initial(thing.grid_h) : initial(thing.grid_w)
            var/h = turned ? initial(thing.grid_w) : initial(thing.grid_h)
            for(var/at_y in 0 to rows.len - h)
                var/list/row = rows[1]
                for(var/at_x in 0 to row.len - w)
                    if(FillGrid(rows, at_x, at_y, w, h))
                        return list(path, number == 1, at_x, at_y, turned, is_free)
    return null

/proc/FillGrid(list/rows, at_x, at_y, w, h)
    for(var/y in at_y + 1 to at_y + h)
        for(var/x in at_x + 1 to at_x + w)
            if(rows[y][x])
                return 0
    for(var/y in at_y + 1 to at_y + h)
        for(var/x in at_x + 1 to at_x + w)
            rows[y][x] = 1
    return 1

// After the character has its place on the map. kit comes from Packing().
/mob/player/proc/TakeStartGear(list/kit)
    var/is_new = !was_dressed
    if(is_new)
        was_dressed = 1
        var/path = BackgroundOutfit(background)
        if(path)
            var/obj/item/bag/outfit/outfit = new path(null)
            // Someone from before there were outfits can wear something already.
            if(!Worn("outfit"))
                Wear(outfit)
            else if(!Stow(outfit))
                outfit.LandOn(loc)
    var/obj/item/bag/worn = Worn("outfit")
    var/has_dropped = 0
    for(var/list/place in kit)
        // Whoever returns to a Universe still has the clothes from the first time.
        if(place[6] && !is_new)
            continue
        var/path = place[1]
        var/obj/item/thing = new path(null)
        var/atom/movable/bag = place[2] ? worn : src
        if(bag && bag.PutInside(thing, place[3], place[4], place[5]))
            continue
        if(!Stow(thing))
            thing.LandOn(loc)
            has_dropped = 1
    RefreshGear()
    if(has_dropped)
        ChatLine("You have no room for everything you brought. The rest lies at your feet.")

// ---- The window

// Everything about one thing that the page shows.
/proc/GoodsRecord(path)
    var/static/list/known = list()
    if(!known[path])
        var/obj/item/thing = new path(null)
        var/list/picture = thing.PanelPicture()
        var/list/record = list("id" = GoodsId(path), "name" = thing.name, "text" = thing.desc,
            "w" = thing.grid_w, "h" = thing.grid_h, "look" = thing.WornLook(),
            "picture" = picture[1], "pw" = picture[2], "ph" = picture[3], "is_weapon" = istype(thing, /obj/item/weapon) ? 1 : 0)
        var/price = LoadoutPrice(path)
        if(price)
            record["credits"] = price
            record["competency"] = CompetencyPrice(price)
        if(thing.hides_hair)
            record["hides_hair"] = thing.hides_hair
        // For the Outfitter: the bodies it is drawn for.
        if(thing.in_outfitter)
            var/list/bodies = PlayableBodies()
            var/list/drawn_for = list()
            for(var/race in bodies)
                for(var/sex in bodies[race])
                    if(IsDrawnFor(path, race, sex))
                        drawn_for += "[race] [sex]"
            record["bodies"] = drawn_for
        var/numbers = thing.ShopNumbers()
        if(numbers)
            record["numbers"] = numbers
        known[path] = list(record, picture[4])
        del(thing)
    return known[path]

// The short line with numbers below a name in the Loadout.
/obj/item/proc/ShopNumbers()
    return ""

/obj/item/armor/ShopNumbers()
    return "[max_points] armor"

/obj/item/armor/helmet/ShopNumbers()
    return "[max_points] armor, head only"

/obj/item/shield/ShopNumbers()
    return "[max_charge] barrier"

/obj/item/weapon/ShopNumbers()
    return "[pellets * burst > 1 ? "[damage] x [pellets * burst]" : damage] damage"

/obj/item/medigel/ShopNumbers()
    return "Heals [healing]"

/obj/item/bag/ShopNumbers()
    return "[bag_w] x [bag_h] squares"

/client
    // Pictures of worn things this player's computer has already.
    var/tmp/list/sent_looks = list()

/client/proc/SendWardrobeGoods()
    var/list/shelves = list()
    var/list/files = list()
    for(var/list/goods in list(OutfitterGoods(), LoadoutGoods()))
        var/list/blocks = list()
        for(var/block in goods)
            var/list/records = list()
            for(var/path in goods[block])
                var/list/known = GoodsRecord(path)
                records += list(known[1])
                files[known[1]["picture"]] = known[2]
            blocks += list(list("name" = block, "goods" = records))
        shelves += list(blocks)
    var/list/clip = GoodsRecord(/obj/item/thermal_clip)
    for(var/file_name in files)
        src << browse_rsc(files[file_name], file_name)
    CallCreatorBody("setGoods", json_encode(list("outfitter" = shelves[1], "loadout" = shelves[2],
        "clip" = clip[1], "free_clips" = FREE_CLIPS,
        "outfit_grid" = list(OUTFIT_W, OUTFIT_H), "pockets_grid" = list(POCKETS_W, POCKETS_H))))

// What is chosen and what is left to pay with, for both windows. number is that of the last
// message from the page, so it knows which of its changes are in here.
/client/proc/SendWardrobe(number = 0)
    var/obj/item/outfit = BackgroundOutfit(character.background)
    CallCreatorBody("setWardrobe", json_encode(list("number" = number,
        "outfitter" = character.outfitter, "loadout" = character.loadout,
        "background" = character.background, "outfit_look" = outfit ? initial(outfit.icon_state) : "",
        "outfit_name" = outfit ? initial(outfit.name) : "",
        "outfit_hides_hair" = outfit ? initial(outfit.hides_hair) : "",
        "competency" = character.CompetencyLeft(),
        "credits" = character.credits_before + character.StartCredits() - character.LoadoutCredits())))
    CallCreator("setLoadoutCost", json_encode(list("competency" = character.LoadoutCompetency(), "credits" = character.LoadoutCredits())))

/client/proc/ReadWardrobe(raw)
    var/list/data
    try
        data = json_decode(raw)
    catch
        data = null
    if(!istype(data, /list))
        return
    var/list/wishes = character.Wishes()
    wishes["outfitter"] = data["outfitter"]
    wishes["loadout"] = data["loadout"]
    CountCredits()
    character.Buy(wishes)
    SaveCharacter()
    SendWardrobe(data["number"])

// The page asks for the pictures of what it wants to show on the body. It asks again if one
// never arrived.
/client/proc/SendLooks(names, sex, is_again = 0)
    if(!istext(names) || !ValidCreatorBody(character.race, sex))
        return
    var/race = character.race
    var/list/ready = list()
    for(var/look in splittext(names, ","))
        var/state = WornState(look, race, sex)
        if(!state || ready.len >= 10)
            continue
        var/id = "[race] [state]"
        if(is_again || !(id in sent_looks))
            sent_looks |= id
            var/number = 0
            for(var/direction in list(SOUTH, WEST, NORTH, EAST))
                src << browse_rsc(LookPicture(race, state, direction), "[LookPictureName(race, state)]_[number++].png")
        ready[look] = LookPictureName(race, state)
    CallCreatorBody("looksReady", json_encode(list("race" = race, "sex" = sex, "files" = ready)))

/proc/LookPicture(race, state, direction)
    var/static/list/made = list()
    var/id = "[race] [state] [direction]"
    if(!made[id])
        made[id] = fcopy_rsc(icon(WornFile(race), state, direction, 1, 0))
    return made[id]

// With a fingerprint, like BodyPictureName().
/proc/LookPictureName(race, state)
    var/static/list/fingerprints = list()
    if(!fingerprints[race])
        fingerprints[race] = copytext(md5(WornFile(race)), 1, 9)
    return "worn_[lowertext(race)]_[state]_[fingerprints[race]]"
