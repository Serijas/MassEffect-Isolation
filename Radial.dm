// The radial menu on Shift. Included by CombatHud.dm.
//
// A ring in three parts (Serijas): at the top left three places for weapons, at the top right
// three for sidearms, and at the bottom six for abilities, which do not exist yet. Their names are
// written on the ring, so players know where to put what (Serijas). In a fight and outside of one, Shift opens it. It stays open until Shift is pressed again, or only while Shift
// is held, as the player likes: "Radial Hold or Press" in the settings.
//
// While it is open, the mouse is free: the aim, the reticle and the view stay where they are,
// see AimHold.dm, and all panels and the things on the floor can be used. After closing it, the
// aim goes on from where it was, wherever the mouse is by then (Serijas).
//
// The ring holds no guns itself. Every gun remembers its place in it, radial_place, and stays in
// its slot or bag. Guns that are worn get the first free place by themselves, and others are
// dragged from the inventory onto a place. A click on a gun takes it in the hand. If it was in a
// bag, it swaps with the one in its slot, provided that there is room for that one (Serijas).
// A right click takes a gun off the ring again, but not out of the bag.
//
// Tools\draw_radial.py draws the pictures. Their colors are Radial, Radial select (below the
// mouse) and Radial active (in the hand) of the interface style.
//
// ABILITIES get the places from RADIAL_ABILITIES on. UpdateRadial() shows them and PressRadial()
// uses them.

#define RADIAL_PLACES 12
#define RADIAL_GUNS 6
// The first place for sidearms, and for abilities.
#define RADIAL_SIDEARMS 4
#define RADIAL_ABILITIES 7
// From the middle of the screen to the edges of the ring, and the size of the picture of one
// place, in pixels. The same numbers are in Tools\draw_radial.py.
#define RADIAL_OUTER 338
#define RADIAL_INNER 236
#define RADIAL_CELL 192
#define RADIAL_SCREEN 704
// Tenths of a second to open and to close, and how large the ring is before and after, in
// percent. The sounds in Tools\make_sounds.py are made to fit.
#define RADIAL_OPENS 3
#define RADIAL_CLOSES 2
#define RADIAL_ZOOM 118
// The pictures of the inventory panel, in percent.
#define RADIAL_GUN_SIZE 70
#define RADIAL_VOLUME 40
// How a place looks.
#define RADIAL_PLAIN 0
#define RADIAL_SELECTED 1
#define RADIAL_ACTIVE 2

/obj/item/weapon
    // Its place in the ring, or 0.
    var/radial_place = 0

/obj/item/weapon/LandOn()
    radial_place = 0
    ..()

// The middle of each place, from the middle of the screen. Printed by Tools\draw_radial.py.
/proc/RadialMiddles()
    var/static/list/middles = list(
        list(-268, 102), list(-204, 202), list(-104, 268),
        list(268, 102), list(204, 202), list(104, 268),
        list(-265, -109), list(-187, -218), list(-67, -279), list(67, -279), list(187, -218), list(265, -109))
    return middles

// ---- The guns in the ring

/mob/player/proc/FitsRadial(obj/item/weapon/gun, place)
    if(place < 1 || place > RADIAL_GUNS)
        return 0
    return gun.FitsSlot("sidearm") ? place >= RADIAL_SIDEARMS : place < RADIAL_SIDEARMS

// Place = gun, for everything that is still carried.
/mob/player/proc/RadialGuns()
    var/list/guns = new /list(RADIAL_GUNS)
    var/list/waiting = list()
    for(var/obj/item/weapon/gun in contents | CarriedThings())
        if(FitsRadial(gun, gun.radial_place) && !guns[gun.radial_place])
            guns[gun.radial_place] = gun
            continue
        gun.radial_place = 0
        if(gun.worn_slot)
            waiting += gun
    for(var/obj/item/weapon/gun in waiting)
        for(var/place in 1 to RADIAL_GUNS)
            if(!guns[place] && FitsRadial(gun, place))
                guns[place] = gun
                gun.radial_place = place
                break
    return guns

// Out of its bag into its slot. What was worn there goes to the inventory, first to where this
// one was. Without room for it, nothing changes. Returns 1 if it worked.
/mob/player/proc/SwapGun(obj/item/weapon/gun)
    var/slot = gun.FitsSlot("sidearm") ? "sidearm" : "primary"
    var/atom/movable/bag = gun.loc
    if(!CanAct() || !(bag in Bags()))
        return 0
    var/obj/item/old = Worn(slot)
    if(old)
        gun.loc = null
        old.worn_slot = ""
        if(!bag.PutInside(old, gun.grid_x, gun.grid_y, gun.is_turned) && !Stow(old))
            old.worn_slot = slot
            gun.loc = bag
            ChatLine("You have no room for the [html_encode(old.NameInText())].")
            return 0
    return Wear(gun, slot)

// ---- What it looks like

/obj/effect/hud/radial
    name = " "
    icon = 'RadialRing.png'
    layer = 5
    // The transform moves it to its place. A screen_loc that reaches over the edge would make the
    // whole screen larger, also if its pixels bring the picture back.
    screen_loc = "1,1"
    var/left = 0
    var/low = 0
    // From the middle of the screen to its own middle.
    var/at_x = 0
    var/at_y = 0
    var/size = RADIAL_SCREEN
    // The mouse finds it. The shade behind the ring lets everything through.
    var/is_solid = 1
    var/zooms = 1
    // 0 for the ring itself and the shade.
    var/place = 0
    // What it shows now, so it only changes when it has to.
    var/shown
    var/client/owner

/obj/effect/hud/radial/shade
    icon = 'RadialShade.png'
    layer = 2
    is_solid = 0
    zooms = 0

/obj/effect/hud/radial/place
    icon = 'Radial.dmi'
    layer = 5.1
    size = RADIAL_CELL

/obj/effect/hud/radial/New(loc, client/new_owner, new_place = 0)
    ..()
    owner = new_owner
    place = new_place
    if(place)
        var/list/middles = RadialMiddles()
        at_x = middles[place][1]
        at_y = middles[place][2]
        icon_state = "slot[place]"
    var/list/tiles = owner.ViewTiles()
    left = tiles[1] * world.icon_size / 2 + at_x - size / 2
    low = tiles[2] * world.icon_size / 2 + at_y - size / 2

/obj/effect/hud/radial/MouseEntered()
    if(owner && place)
        owner.HoverRadial(place, 1)

/obj/effect/hud/radial/MouseExited()
    if(owner && place)
        owner.HoverRadial(place, 0)

// Everything grows from the middle of the screen, not from its own.
/obj/effect/hud/radial/proc/Zoom(is_opening)
    mouse_opacity = is_opening && is_solid
    var/matrix/near = matrix(1, 0, left, 0, 1, low)
    var/matrix/far = near
    if(zooms)
        var/zoom = RADIAL_ZOOM / 100
        far = matrix(zoom, 0, left + at_x * (zoom - 1), 0, zoom, low + at_y * (zoom - 1))
    if(is_opening)
        transform = far
        alpha = 0
        animate(src, transform = near, alpha = 255, time = RADIAL_OPENS, easing = CUBIC_EASING | EASE_OUT)
    else
        animate(src, transform = far, alpha = 0, time = RADIAL_CLOSES, easing = CUBIC_EASING | EASE_IN)

// Red in the pictures becomes the color, green a lighter and blue a darker one.
/proc/RadialTint(color, darkness)
    return list(color, MixColors(color, "#FFFFFF", 0.6), MixColors(color, "#000000", darkness))

/obj/effect/hud/radial/proc/Show(obj/item/weapon/gun, look)
    var/list/style = owner.style
    var/new_look = "\ref[gun] [look] [style["radial"]] [style["radial_select"]] [style["radial_active"]]"
    if(new_look == shown)
        return
    shown = new_look
    color = look == RADIAL_PLAIN ? RadialTint(style["radial"], 0.8) : RadialTint(style["radial_select"], 0.6)
    name = gun ? gun.name : place < RADIAL_SIDEARMS ? "Free place for a weapon" : place < RADIAL_ABILITIES ? "Free place for a sidearm" : "Free place for an ability"
    mouse_over_pointer = gun ? MOUSE_ACTIVE_POINTER : MOUSE_INACTIVE_POINTER
    overlays.Cut()
    if(look == RADIAL_ACTIVE)
        var/image/edge = image('Radial.dmi', "edge[place]")
        edge.appearance_flags = RESET_COLOR
        edge.color = RadialTint(style["radial_active"], 0)
        overlays += edge
    if(gun)
        var/image/picture = image('WeaponModels.dmi', gun.icon_state)
        picture.appearance_flags = RESET_COLOR
        // Pictures of 128 x 64.
        picture.pixel_x = (RADIAL_CELL - 128) / 2
        picture.pixel_y = (RADIAL_CELL - 64) / 2
        picture.transform = matrix(RADIAL_GUN_SIZE / 100, 0, 0, 0, RADIAL_GUN_SIZE / 100, 0)
        overlays += picture

/client
    var/tmp/is_radial_open = 0
    // Remembered per player: only open while Shift is held. Otherwise a press opens it and
    // another one closes it, which is the standard (Serijas).
    var/tmp/radial_holds = 0
    var/tmp/is_radial_key_down = 0
    var/tmp/radial_key_time = 0
    // The place below the mouse, or 0.
    var/tmp/radial_over = 0
    // The shade, the ring and the places, in this order.
    var/tmp/list/radial_parts
    // Every opening and closing has its own number, so an old one never ends a new one.
    var/tmp/radial_token = 0

// Called when the style changes.
/client/proc/ColorRadial()
    if(!radial_parts)
        return
    for(var/obj/effect/hud/radial/part in radial_parts)
        if(!part.place)
            part.color = RadialTint(style["radial"], 0.8)
    UpdateRadial()

/client/proc/HoverRadial(place, is_inside)
    if(is_inside)
        radial_over = place
    else if(radial_over == place)
        radial_over = 0
    UpdateRadial()

// Called by CombatTick(), too, because guns come, go and get drawn.
/client/proc/UpdateRadial()
    if(!is_radial_open)
        return
    var/mob/player/player = mob
    if(!istype(player) || player.IsDown() || player.is_ghosting)
        CloseRadial()
        return
    var/list/guns = player.RadialGuns()
    for(var/obj/effect/hud/radial/part in radial_parts)
        if(!part.place)
            continue
        var/obj/item/weapon/gun = part.place <= RADIAL_GUNS ? guns[part.place] : null
        var/is_active = gun && gun == player.weapon && (player.is_drawn || player.work == "DRAWING")
        part.Show(gun, is_active ? RADIAL_ACTIVE : radial_over == part.place ? RADIAL_SELECTED : RADIAL_PLAIN)

// ---- Opening and closing

/client/proc/OpenRadial()
    var/mob/player/player = mob
    if(is_radial_open || !combat_hud || !istype(player) || player.IsDown() || player.is_ghosting)
        return
    is_radial_open = 1
    radial_token++
    CloseContextMenu()
    if(!radial_parts)
        radial_parts = list(new /obj/effect/hud/radial/shade(null, src), new /obj/effect/hud/radial(null, src))
        for(var/place in 1 to RADIAL_PLACES)
            radial_parts += new /obj/effect/hud/radial/place(null, src, place)
    radial_over = isnull(hand_x) ? 0 : RadialPlaceAt(hand_x, hand_y)
    ColorRadial()
    for(var/obj/effect/hud/radial/part in radial_parts)
        part.Zoom(1)
    screen |= radial_parts
    CheckAimHold(1)
    src << sound('sounds/radial_open.ogg', volume = RADIAL_VOLUME)

/client/proc/CloseRadial()
    if(!is_radial_open)
        return
    is_radial_open = 0
    radial_over = 0
    var/token = ++radial_token
    for(var/obj/effect/hud/radial/part in radial_parts)
        part.Zoom(0)
    CheckAimHold(0)
    src << sound('sounds/radial_close.ogg', volume = RADIAL_VOLUME)
    spawn(RADIAL_CLOSES + 1)
        if(radial_token == token && radial_parts)
            screen -= radial_parts

// At once and without a sound, when the player loses their body.
/client/proc/RemoveRadial()
    is_radial_open = 0
    is_radial_key_down = 0
    radial_over = 0
    radial_token++
    if(radial_parts)
        screen -= radial_parts
    radial_parts = null

/client/verb/RadialKeyDown()
    set name = ".radial-down"
    set hidden = 1
    // Never queued behind other commands, or the aim would slip first.
    set instant = 1
    // Ctrl and Shift together shuffle in bigger steps.
    if(is_radial_key_down || is_turning || is_typing || !istype(mob, /mob/player))
        return
    is_radial_key_down = 1
    radial_key_time = world.time
    // The key may come from a panel, see Theme.js.
    winset(src, "mapwindow.map", "focus=true")
    if(is_radial_open && !radial_holds)
        CloseRadial()
    else
        OpenRadial()

/client/verb/RadialKeyUp()
    set name = ".radial-up"
    set hidden = 1
    set instant = 1
    is_radial_key_down = 0
    if(radial_holds)
        CloseRadial()

// Nobody hears of a key that is let go in another window. The next move of the mouse over the map
// tells. One that was still on its way when the key went down does not count.
/client/proc/NoteRadialKey(is_down)
    if(!is_down && is_radial_key_down && world.time > radial_key_time + 3)
        RadialKeyUp()

/client/verb/RadialMode()
    set name = "Radial Hold or Press"
    set category = "Settings"
    radial_holds = !radial_holds
    SaveInterfacePreferences()
    CloseRadial()
    ChatLine(radial_holds ? "The radial menu is open while you hold Shift." : "Press Shift to open the radial menu, and again to close it.")

// ---- Using it

// The place at these pixels of the screen, from its lower left corner. 0 for none.
/client/proc/RadialPlaceAt(across, up)
    var/list/tiles = ViewTiles()
    across -= tiles[1] * world.icon_size / 2
    up -= tiles[2] * world.icon_size / 2
    var/out = sqrt(across ** 2 + up ** 2)
    if(out < RADIAL_INNER || out > RADIAL_OUTER)
        return 0
    var/list/middles = RadialMiddles()
    var/best = 0
    var/least = 0
    for(var/place in 1 to RADIAL_PLACES)
        var/away = sqrt((middles[place][1] - across) ** 2 + (middles[place][2] - up) ** 2)
        if(!best || away < least)
            best = place
            least = away
    // The gaps between the three parts.
    if(abs(across) < 46 && up > 0 || abs(up) < 44)
        return 0
    return best

// Called by MouseDown() for a click on the ring.
/client/proc/PressRadial(place, is_left)
    CloseContextMenu()
    var/mob/player/player = mob
    if(!is_radial_open || place < 1 || place > RADIAL_GUNS || !istype(player))
        return
    var/list/guns = player.RadialGuns()
    var/obj/item/weapon/gun = guns[place]
    if(!gun)
        return
    if(!is_left)
        // One that is worn would come back at once.
        if(!gun.worn_slot)
            gun.radial_place = 0
            UpdateRadial()
        return
    if(!player.CanAct() || player.work)
        return
    var/is_in_hand = gun == player.weapon && player.is_drawn
    // An arm that is too badly hurt changes nothing, DrawGun() only says so.
    if(!is_in_hand && player.CanLift(gun))
        // Without room it stays open, so the player can make some.
        if(!gun.worn_slot && !player.SwapGun(gun))
            return
    if(!radial_holds)
        CloseRadial()
    if(is_in_hand)
        player.HolsterGun()
    else
        player.DrawGun(gun)
    UpdateRadial()

// Something was dragged out of the inventory to these pixels of the screen. Returns 1 if the ring
// takes care of it. Whatever is no gun flies through.
/client/proc/DropOnRadial(obj/item/weapon/gun, across, up)
    var/mob/player/player = mob
    if(!is_radial_open || !istype(gun) || !istype(player) || !player.Carries(gun))
        return 0
    var/place = RadialPlaceAt(across, up)
    if(!place)
        return 0
    if(!player.FitsRadial(gun, place))
        ChatLine("That place is for [place < RADIAL_SIDEARMS ? "larger weapons" : place < RADIAL_ABILITIES ? "sidearms" : "abilities"].")
        return 1
    var/list/guns = player.RadialGuns()
    var/obj/item/weapon/other = guns[place]
    // The two trade places.
    if(other)
        other.radial_place = gun.radial_place
    gun.radial_place = place
    UpdateRadial()
    return 1
