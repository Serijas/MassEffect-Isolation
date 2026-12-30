// Dropping, throwing and picking up with the mouse, and the window Search. Included by
// Combat.dm.
//
// Whatever is dragged out of the inventory panel goes to the place below the mouse (Serijas):
// on the own tile and the 8 around it, it is put down, and from 2 tiles on it is thrown. A
// throw reaches THROW_REACH tiles and passes over people and low cover. A wall, a closed door
// or a barrier in the way stops it, and it lands on the last free tile before that.
//
// A left click on a thing within 1 tile picks it up (Serijas), also with a gun in the hand.
// A click on a person is always for the person.
//
// Held and dragged, the thing goes where the button is let go (Serijas): into a slot or onto a
// square of the inventory, or somewhere else on the floor. Its picture stays at the mouse over
// the panel and the map, in both directions (Serijas), see "Dragging" below.
//
// Search is always the second line of the right-click menu (Serijas). Its window,
// SearchWindow.html, lists what can be picked up on that tile, and closes by itself when the
// character can't reach the tile any more.
//
// A NEW SURFACE, such as a table, needs surface_height: how many pixels above the middle of
// its tile things lie on it.

#define THROW_REACH 5
// Tenths of a second in the air: this, and 1 more for every tile.
#define THROW_LEAST_TIME 2
// How high it flies in the middle of the way, in pixels.
#define THROW_ARC 28
// How far from the middle of a tile a thing can lie, in pixels, on the floor and on a surface.
#define LAY_ASIDE 20
#define LAY_ASIDE_SURFACE 14
// A click this many pixels beside the picture of a thing still counts.
#define CLICK_BESIDE 4

/obj
    // 0: nothing can lie on it.
    var/surface_height = 0

/obj/item
    // Nobody catches it before that.
    var/tmp/flies_until = 0

// Can things lie here, and fly over it?
/proc/TakesThings(turf/tile)
    if(!tile || tile.density)
        return 0
    for(var/obj/thing in tile)
        if(thing.density && !thing.surface_height)
            return 0
    return 1

// Puts it on a tile, this many pixels beside the middle. Everything that gets to the floor
// comes through here, because on a surface it is drawn among the people.
/obj/item/proc/LandOn(turf/tile, at_x = 0, at_y = 0)
    worn_slot = ""
    plane = initial(plane)
    layer = initial(layer)
    for(var/obj/surface in tile)
        if(surface.density && surface.surface_height)
            plane = PEOPLE_PLANE
            // Just in front of the surface.
            layer = DepthLayer(tile.y) - 0.0001
            at_x = max(-LAY_ASIDE_SURFACE, min(at_x, LAY_ASIDE_SURFACE))
            at_y = surface.surface_height
    pixel_x = at_x
    pixel_y = at_y
    loc = tile

// It lies there already, only the picture still flies.
/obj/item/proc/FlyFrom(turf/start)
    var/time = THROW_LEAST_TIME + get_dist(start, src)
    var/end_x = pixel_x
    var/end_y = pixel_y
    flies_until = world.time + time
    pixel_x += (start.x - x) * world.icon_size
    pixel_y += (start.y - y) * world.icon_size
    animate(src, pixel_x = end_x, pixel_y = end_y, time = time)
    animate(src, pixel_z = THROW_ARC, time = time / 2, easing = SINE_EASING | EASE_OUT, flags = ANIMATION_PARALLEL)
    animate(pixel_z = 0, time = time / 2, easing = SINE_EASING | EASE_IN)

// ---- Out of the inventory

// The last free tile on the straight way to this one.
/mob/player/proc/ThrowSpot(turf/goal)
    var/turf/last = loc
    var/far = get_dist(src, goal)
    for(var/i in 1 to min(far, THROW_REACH))
        var/turf/tile = locate(x + round((goal.x - x) * i / far, 1), y + round((goal.y - y) * i / far, 1), z)
        if(!TakesThings(tile))
            break
        // Not diagonally through a gap that is none.
        if(tile.x != last.x && tile.y != last.y && !TakesThings(locate(tile.x, last.y, z)) && !TakesThings(locate(last.x, tile.y, z)))
            break
        last = tile
    return last

// The place is in pixels on the map.
/mob/player/proc/PutAt(obj/item/thing, map_x, map_y)
    var/size = world.icon_size
    var/turf/goal = locate(round(map_x / size) + 1, round(map_y / size) + 1, z)
    if(!goal || !CanAct())
        return
    if(get_dist(src, goal) > 1 && !CheckHand())
        return
    var/turf/spot = ThrowSpot(goal)
    var/at_x = 0
    var/at_y = 0
    if(spot == goal)
        at_x = max(-LAY_ASIDE, min(round(map_x - (goal.x - 0.5) * size, 1), LAY_ASIDE))
        at_y = max(-LAY_ASIDE, min(round(map_y - (goal.y - 0.5) * size, 1), LAY_ASIDE))
    var/is_thrown = get_dist(src, spot) > 1
    thing.LandOn(spot, at_x, at_y)
    if(is_thrown)
        thing.FlyFrom(loc)
    RefreshGear()
    ShowToWatchers(FormatChatAction("[is_thrown ? "throws" : "drops"] [thing.WithArticle()]."))

/mob/player/proc/Carries(obj/item/thing)
    return thing && (thing in contents + CarriedThings())

// GearWindow.html only knows where the mouse was let go in the game window, in pixels from
// the upper left corner. The map lies beside the panel, in the middle of its control.
/client/proc/PutAtMouse(obj/item/thing, at_x, at_y)
    var/mob/player/player = mob
    var/list/answer = params2list(winget(src, "mainwindow.mainvsplit;mapwindow.map", "pos;size;view-size"))
    // The answer takes a moment. Meanwhile the thing can be gone, or the player.
    if(!istype(player) || mob != player || (!player.Carries(thing) && !player.MayPickUp(thing)))
        return
    var/list/corner = splittext("[answer["mainwindow.mainvsplit.pos"]]", ",")
    var/list/control = splittext("[answer["mainwindow.mainvsplit.size"]]", "x")
    var/list/shown = splittext("[answer["mapwindow.map.view-size"]]", "x")
    var/list/tiles = splittext("[view]", "x")
    var/list/camera = bounds
    if(corner.len != 2 || control.len != 2 || shown.len != 2 || !camera || camera.len < 2)
        return
    var/view_width = (tiles.len > 1 ? text2num(tiles[1]) : view * 2 + 1) * world.icon_size
    var/view_height = (tiles.len > 1 ? text2num(tiles[2]) : view * 2 + 1) * world.icon_size
    var/shown_width = text2num(shown[1])
    var/shown_height = text2num(shown[2])
    if(!shown_width || !shown_height)
        return
    var/across = (at_x - text2num(corner[1]) - (text2num(control[1]) - shown_width) / 2) * view_width / shown_width
    var/up = view_height - (at_y - text2num(corner[2]) - (text2num(control[2]) - shown_height) / 2) * view_height / shown_height
    // Beside the map, for example over the chat: it stays in the inventory.
    if(across < 0 || up < 0 || across >= view_width || up >= view_height)
        return
    // A gun over the radial menu gets a place in it.
    if(DropOnRadial(thing, across, up))
        return
    player.PutAt(thing, camera[1] - 1 + across, camera[2] - 1 + up)

// ---- Picking up

/mob/player/proc/MayPickUp(obj/item/thing)
    if(!thing || !isturf(thing.loc) || world.time < thing.flies_until)
        return 0
    if(!CanReach(thing))
        ChatLine("You can't reach that from here.")
        return 0
    return CheckHand()

// Into a bag, or else to a free slot where it can be worn. Nothing in here and in PickUpInto()
// waits, so two players can never get the same thing.
/mob/player/proc/PickUp(obj/item/thing)
    if(!MayPickUp(thing))
        return 0
    if(!Stow(thing) && !WearIfFree(thing))
        ChatLine("You have no room for the [html_encode(thing.NameInText())].")
        return 0
    RefreshGear()
    ShowToWatchers(FormatChatAction("picks up [thing.WithArticle()]."))
    return 1

// Into this slot, or onto this square of a bag.
/mob/player/proc/PickUpInto(obj/item/thing, slot, atom/movable/bag, at_x, at_y, turned)
    if(!MayPickUp(thing))
        return 0
    if(slot)
        if(!Wear(thing, slot))
            return 0
    else if(!istype(bag) || bag == thing || !(bag in Bags()) || !bag.PutInside(thing, at_x, at_y, turned))
        return 0
    RefreshGear()
    ShowToWatchers(FormatChatAction("picks up [thing.WithArticle()]."))
    return 1

/mob/player/proc/WearIfFree(obj/item/thing)
    for(var/slot in splittext(thing.fits, ","))
        if(length(slot) && !Worn(slot))
            return Wear(thing, slot)
    return 0

// Is its picture at this pixel of its tile, or close beside it?
/obj/proc/IsDrawnAt(at_x, at_y)
    var/static/list/pictures = list()
    var/id = "[icon] [icon_state]"
    if(!pictures[id])
        pictures[id] = icon(icon, icon_state, SOUTH, 1, 0)
    var/icon/picture = pictures[id]
    at_x = round(at_x - pixel_x, 1)
    at_y = round(at_y - pixel_y, 1)
    for(var/aside in list(0, -CLICK_BESIDE, CLICK_BESIDE))
        for(var/above in list(0, -CLICK_BESIDE, CLICK_BESIDE))
            var/look_x = at_x + aside
            var/look_y = at_y + above
            if(look_x >= 1 && look_y >= 1 && look_x <= picture.Width() && look_y <= picture.Height() && picture.GetPixel(look_x, look_y))
                return 1
    return 0

// What a click is meant for. BYOND only knows what is below the real mouse. While the reticle is
// apart from it, this finds what is drawn below the reticle, without its sway, like for every
// other click. Null if the player sees nothing there.
/client/proc/ThingAtAim(atom/object)
    if(!IsReticleApart() || istype(object, /obj/context_menu) || istype(object, /obj/effect/hud/radial))
        return object
    var/mob/player/player = mob
    var/list/place = HandPlace()
    if(!istype(player) || !place)
        return object
    // Whoever stands further south is in front.
    var/mob/player/best
    for(var/mob/player/person in range(SIGHT_RANGE, player))
        if(person.is_ghosting || !player.CanSee(person) || (best && person.y >= best.y))
            continue
        var/list/beside = player.MouseBeside(person, 1)
        if(person.PartAt(beside[1], beside[2], 1))
            best = person
    var/atom/thing = ThingDrawnAt(place[1], place[2], player.z)
    if(best && (!thing || isturf(thing) || best.y <= thing.y))
        return best
    var/turf/tile = TurfOf(thing)
    var/turf/center = TurfOf(eye)
    if(!tile || !center || !(tile in view(get_dist(center, tile), center)))
        return null
    var/obj/surface = thing
    if(isturf(thing) || (istype(surface) && surface.surface_height))
        var/size = world.icon_size
        for(var/obj/item/item in range(1, tile))
            // What lies on top comes last.
            if(isturf(item.loc) && player.CanSee(item) && item.IsDrawnAt(place[1] - (item.x - 1) * size, place[2] - (item.y - 1) * size))
                thing = item
    if(!isturf(thing))
        return thing
    // An open door has no density. Its picture reaches over the tile behind it.
    for(var/turf/stand in list(get_step(tile, SOUTH), tile))
        for(var/obj/part in stand)
            if((istype(part, /obj/door) || istype(part, /obj/effect/door_part)) && part.IsDrawnAt(place[1] - (part.x - 1) * world.icon_size, place[2] - (part.y - 1) * world.icon_size))
                return part
    return thing

// The thing that was clicked, see ThingAtAim(). The own body hides what lies at its feet, so a click on it
// looks below. Other people, doors and walls are never looked through.
/client/proc/ItemBelowMouse(atom/object)
    if(istype(object, /obj/item) && isturf(object.loc))
        return object
    var/obj/surface = object
    if(object != mob && !istype(object, /turf/floor) && !(istype(surface) && surface.surface_height))
        return null
    var/list/place = FreeHandPlace()
    if(!place)
        return null
    var/size = world.icon_size
    for(var/obj/item/thing in range(1, mob))
        // What lies on top comes last.
        if(isturf(thing.loc) && thing.IsDrawnAt(place[1] - (thing.x - 1) * size, place[2] - (thing.y - 1) * size))
            . = thing

// Called by MouseDown(). Returns 1 if the click was for a thing, so no shot follows.
/client/proc/ClickItem(atom/object)
    var/mob/player/player = mob
    if(!istype(player) || !player.CanAct())
        return 0
    var/obj/item/thing = ItemBelowMouse(object)
    if(!thing || world.time < thing.flies_until || !player.CanSee(thing))
        return 0
    // While the radial menu is open, a click never shoots.
    if(player.HoldsGun() && !is_aim_held)
        var/mob/player/person = player.PersonBelowMouse()
        // A dead body is not in the way of what lies on it.
        if(get_dist(player, thing) > 1 || (person && !person.IsDead()))
            return 0
    // Nobody can drag it without the panel, and it says why something is out of reach.
    if(!gear_ready || !player.CanReach(thing))
        player.PickUp(thing)
    else
        LiftItem(thing)
    return 1

// ---- Dragging
//
// GearWindow.html does it all, also for things on the floor, because a page can ask where the
// mouse is without the way to the server. It hears of every press of a button from the macros
// MouseDown and MouseUp in Interface.dmf, and then tells HandleGear() what was dragged where.
// A page can not draw beside itself. So the picture is a small window without a frame,
// "dragwindow" in Interface.dmf, that the page moves along with the mouse. It is always there,
// because opening it would take the keyboard, but unseen and off the screen.

// The transparent-color of dragwindow. Must not appear in the picture of a thing.
#define SEE_THROUGH "#010203"
// Pictures that are kept. Every size of the menu font needs its own.
#define CARRIED_KEPT 200

/client
    // What the left button holds, until it is let go.
    var/tmp/obj/item/lifted

// The page decides whether this is a click or a drag.
/client/proc/LiftItem(obj/item/thing)
    var/mob/player/player = mob
    lifted = thing
    SendPicture(thing)
    src << output(list2params(list(json_encode(player.GearRecord(thing)))), "gearbrowser:lift")

// The key R. Returns 1 if there was something to turn.
/client/proc/TurnLifted()
    if(!lifted)
        return 0
    src << output("", "gearbrowser:turnDrag")
    return 1

// The mouse moves without a button, but nobody has heard that it was let go.
/client/proc/ForgetLifted()
    if(lifted)
        lifted = null
        StopDragging()

/client/proc/StopDragging()
    lifted = null
    if(gear_ready)
        src << output("", "gearbrowser:endDrag")
    HideCarried()

/client/proc/HideCarried()
    winset(src, "dragwindow", "pos=-9000,-9000;alpha=0")

// The picture for dragwindow in its final size. Its pixels are either there or not: a mixture
// with the color that is seen through would leave a dark edge.
/proc/CarriedPicture(obj/item/thing, wide, high, turned)
    var/static/list/known = list()
    var/list/plain = thing.PanelPicture()
    var/id = "[plain[1]] [wide] [high] [turned]"
    if(!known[id])
        if(known.len >= CARRIED_KEPT)
            known.Cut()
        var/icon/picture = icon(plain[4])
        picture.Scale(turned ? high : wide, turned ? wide : high)
        if(turned)
            // Only a square turns without losing its ends.
            var/most = max(wide, high)
            picture.Crop(1, 1, most, most)
            picture.Turn(90)
            // What was at the bottom is at the left now, and the left end at the top.
            picture.Crop(1, most - high + 1, wide, most)
        picture.MapColors(1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,255, 0,0,0,-127)
        var/icon/whole = icon(picture)
        whole.DrawBox(SEE_THROUGH, 1, 1, wide, high)
        whole.Blend(picture, ICON_OVERLAY)
        known[id] = fcopy_rsc(whole)
    return known[id]

// As large as the page has it, in pixels of the screen.
/client/proc/ShowCarried(list/fields)
    var/mob/player/player = mob
    var/obj/item/thing = locate(fields["item"])
    var/wide = text2num(fields["wide"])
    var/high = text2num(fields["high"])
    if(!istype(player) || !istype(thing) || !isnum(wide) || !isnum(high) || wide < 1 || high < 1 || wide > 1000 || high > 1000)
        return
    if(!player.Carries(thing) && !(isturf(thing.loc) && player.CanReach(thing)))
        return
    wide = round(wide)
    high = round(high)
    winset(src, null, "dragwindow.size=[wide]x[high];dragwindow.picture.image=\ref[CarriedPicture(thing, wide, high, text2num(fields["turned"]))]")
    src << output("[text2num(fields["number"])]", "gearbrowser:carriedReady")

// Something from the floor was let go.
/client/proc/TakeLifted(list/fields)
    var/mob/player/player = mob
    var/obj/item/thing = locate(fields["item"])
    // Someone else may have been faster.
    if(istype(player) && istype(thing) && isturf(thing.loc))
        var/at_x = text2num(fields["x"])
        var/at_y = text2num(fields["y"])
        if(fields["slot"])
            player.PickUpInto(thing, fields["slot"])
        else if(fields["bag"])
            if(isnum(at_x) && isnum(at_y))
                player.PickUpInto(thing, null, fields["bag"] == "pockets" ? player : locate(fields["bag"]), round(at_x), round(at_y), text2num(fields["turned"]))
        else if(isnum(at_x) && isnum(at_y))
            PutAtMouse(thing, at_x, at_y)
        else
            player.PickUp(thing)
    SendGear(1)

// ---- The window Search

/client
    var/tmp/turf/search_tile
    // The page can take a new list.
    var/tmp/search_ready = 0
    var/tmp/search_sent
    // It has had its first place, beside the inventory. From then on the player decides.
    var/tmp/search_placed = 0

/client/proc/OpenSearch(turf/tile)
    var/mob/player/player = mob
    if(!istype(player) || !tile)
        return
    if(!player.CanReach(tile))
        ChatLine("You can't reach that from here.")
        return
    search_tile = tile
    search_ready = 0
    search_sent = null
    OpenWindow(ThemedPage(file2text('SearchWindow.html')), "search", "Search", 380, 300, "search=close")
    if(!search_placed && gear_ready)
        search_placed = 1
        src << output("", "gearbrowser:placeSearch")
    // The keyboard stays with the game.
    CloseChatLine()

/client/proc/CloseSearch()
    if(!search_tile)
        return
    search_tile = null
    src << browse(null, "window=search")

/client/proc/SearchData()
    var/list/things = list()
    for(var/obj/item/thing in search_tile)
        if(world.time >= thing.flies_until)
            things[++things.len] = list("id" = "\ref[thing]", "name" = thing.name)
    return json_encode(things)

// Called by CombatTick(), so the list is never older than that.
/client/proc/UpdateSearch()
    if(!search_tile)
        return
    var/mob/player/player = mob
    if(!istype(player) || !player.CanReach(search_tile))
        CloseSearch()
        return
    if(!search_ready)
        return
    var/data = SearchData()
    if(data == search_sent)
        return
    search_sent = data
    src << output(list2params(list(data)), "search.browser:setThings")

/client/proc/HandleSearch(list/fields)
    switch(fields["search"])
        if("ready")
            search_ready = 1
            search_sent = null
            UpdateSearch()
            return
        if("close")
            CloseSearch()
        if("take")
            var/obj/item/thing = locate(fields["item"])
            var/mob/player/player = mob
            // Someone else may have been faster.
            if(istype(player) && istype(thing) && search_tile && thing.loc == search_tile)
                player.PickUp(thing)
            UpdateSearch()
    CloseChatLine()
