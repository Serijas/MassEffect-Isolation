// Hydraulic double doors: two halves that slide sideways into the frame.
// Included by Objects.dm. Door.dmi is 64 x 128 pixels, as tall as a person, with
// the states "closed", "opening", "open" and "closing".
//
// With walls above and below, a door turns sideways by itself and uses
// DoorSide.dmi: 64 x 128 pixels, seen from the edge, with the same four states.
// Its upper half stands in front of the wall above.
//
// The light is a picture of its own, DoorGlow.dmi, so it can change and fade:
//   green   accessible              access  bright green, about to open
//   orange  maintained or hacked    red     locked, denies entry
//   alarm   blinks red under a flashing lamp: sealed by a safety alarm
//           DoorAlarm.dmi (192 x 192) is the lamp's light on the surroundings
// No light at all means that the door malfunctions and does not react.
// Each exists for the front door ("front_red") and for the sideways door
// ("side_red"). The states ending in "_in" and "_out" are the glitches while the
// interface appears and disappears. The "map" states in Door.dmi are only shown in the map editor.

// A door consists of one or more pieces that always act together. The double
// door has two: DoorDouble.dmi and DoorDoubleGlow.dmi hold a "left_" and a
// "right_" leaf, and an "upper_" and a "lower_" one for the sideways version.
// The three-part door works the same way with DoorThree.dmi and
// DoorThreeGlow.dmi. Its bottom part is simply drawn half on each piece.
// The cargo door is three tiles wide: "left_", "center_" and "right_", or
// "lower_", "middle_" and "upper_" sideways.

// Tenths of a second.
#define DOOR_SLIDE_TIME 5.6
// The halves are far enough apart to look and step through after this long.
#define DOOR_GAP_TIME 3
#define DOOR_AUTO_CLOSE 80
// When someone uses the door, its light flares up for this long and then fades.
#define DOOR_ACCESS_TIME 7
// As long as the "_out" pictures in DoorGlow.dmi: 7 frames of 0.8 each.
#define DOOR_FADE_TIME 5.6
// Slightly shorter than the "_in" pictures, so their full light is still on.
#define DOOR_APPEAR_TIME 5.2
// The halves start to move this long after the light starts to fade.
#define DOOR_FADE_LEAD 2
// A door that denies entry flickers at most this often while somebody pushes against it.
#define DOOR_DENY_PAUSE 15
#define KNOCK_PAUSE 15

var/global/list/all_doors = list()

/obj/door
    name = "Door"
    icon = 'Door.dmi'
    icon_state = "map"
    density = 1
    opacity = 1
    mouse_over_pointer = MOUSE_ACTIVE_POINTER
    // Doors stand among people, so whoever is further south covers the other.
    // Like a wall, a door stays visible behind your back.
    plane = PEOPLE_PLANE
    var/is_open = 0
    var/is_sideways = 0
    var/is_locked = 0
    // Someone maintains or hacks the door. It does not open meanwhile.
    var/is_in_maintenance = 0
    // A safety breach seals the door. It closes by itself if it is open.
    var/is_alarmed = 0
    var/is_broken = 0
    var/tmp/is_sliding = 0
    // The light flares up or fades, and the door opens in a moment.
    var/tmp/is_waking = 0
    // Everything that belongs to this door, see /datum/door_piece.
    var/tmp/list/pieces = list()
    // The light that stays on without the interface, or null for none.
    var/tmp/idle_light
    // Only doors that had an alarm have one of these.
    var/tmp/obj/effect/alarm_light/alarm_light
    // Moves that light to the lamp of this door.
    var/tmp/alarm_x = -64
    var/tmp/alarm_y = -32
    var/tmp/glow_change = 0
    // What the interface shows right now, or null without light.
    var/tmp/shown_light
    var/tmp/next_deny = 0
    // Set this to 0 on the map for a door that stays open.
    var/closes_by_itself = 1
    // Doors that are several tiles wide have these two pictures.
    var/wide_length = 2
    var/wide_icon
    var/wide_light_icon
    // Sideways, a beam runs above the passage and people walk underneath it.
    var/has_beam = 0
    // The door only opens for someone at its middle, where the controls are.
    var/has_middle_controls = 0
    // How long it takes to open and to close, to become passable while opening,
    // and to block the view while closing.
    var/slide_time = DOOR_SLIDE_TIME
    var/close_time = DOOR_SLIDE_TIME
    var/gap_time = DOOR_GAP_TIME
    var/shut_time = DOOR_GAP_TIME
    // Descriptions begin with this sentence.
    var/build = "A pressurized double door."
    var/tmp/close_timer = 0
    var/tmp/next_knock = 0

/obj/door/locked
    name = "Door"
    icon_state = "map_locked"
    is_locked = 1

/obj/door/maintenance
    name = "Door"
    icon_state = "map_maintenance"
    is_in_maintenance = 1

/obj/door/alarm
    name = "Door"
    icon_state = "map_alarm"
    is_alarmed = 1

/obj/door/broken
    name = "Door"
    icon_state = "map_broken"
    is_broken = 1

/obj/effect/door_glow
    name = "door light"
    icon = 'DoorGlow.dmi'
    icon_state = "off"
    density = 0
    mouse_opacity = 0

/obj/effect/alarm_light
    name = "alarm light"
    icon = 'DoorAlarm.dmi'
    icon_state = "alarm"
    density = 0
    mouse_opacity = 0
    alpha = 0
    // It falls on the walls and the floor, underneath the door and people.
    plane = GROUND_PLANE
    layer = 2.9

/obj/door/New()
    ..()
    all_doors += src
    // Wait until the walls around it exist, too.
    spawn(0)
        FitIntoWall()

/obj/door/proc/FitIntoWall()
    if(wide_icon)
        FitIntoWideWall()
        return
    is_sideways = WallAt(0, 1) && WallAt(0, -1) && !(WallAt(1, 0) && WallAt(-1, 0))
    if(is_sideways)
        icon = 'DoorSide.dmi'
    AddPiece(src, "", is_sideways ? "side_" : "front_", 'DoorGlow.dmi')
    SetBodies("closed")
    RefreshLight()

/obj/door/proc/WallAt(x_offset, y_offset)
    var/turf/tile = locate(x + x_offset, y + y_offset, z)
    return tile && tile.density

/obj/door/Del()
    all_doors -= src
    for(var/datum/door_piece/piece in pieces)
        if(piece.body != src)
            del(piece.body)
    pieces.Cut()
    ..()

// ---- The pieces

// One visible part of a door: what stands on the tile, and the light on it.
/datum/door_piece
    var/obj/body
    var/obj/effect/door_glow/light
    // What the names of its pictures begin with, for example "left_".
    var/body_prefix = ""
    var/light_prefix = ""

/obj/door/proc/AddPiece(obj/body, body_prefix, light_prefix, light_icon)
    var/datum/door_piece/piece = new
    piece.body = body
    piece.body_prefix = body_prefix
    piece.light_prefix = light_prefix
    if(is_sideways)
        // It lies flat like the walls beside it, so people walk over it.
        body.plane = GROUND_PLANE
        body.layer = OBJ_LAYER
    else
        // Slightly behind a person who stands in the doorway.
        body.plane = PEOPLE_PLANE
        body.layer = DepthLayer(body.y) - 0.0005
    piece.light = new
    piece.light.icon = light_icon
    // Just above the door, but still behind a person in the doorway.
    piece.light.plane = body.plane
    piece.light.layer = body.layer + 0.0001
    body.vis_contents += piece.light
    pieces += piece

/obj/door/proc/SetBodies(state)
    for(var/datum/door_piece/piece in pieces)
        piece.body.icon_state = "[piece.body_prefix][state]"
        // The holes in it only fit the closed door.
        for(var/obj/effect/shot_hole/hole in piece.body.shot_holes)
            animate(hole, alpha = state == "closed" ? 255 : 0, time = 2)
        // Together with its other animation, the change to dark.
        for(var/obj/effect/blood/mark in piece.body.blood_marks)
            animate(mark, alpha = state == "closed" ? 255 : 0, time = 2, flags = ANIMATION_PARALLEL)

/obj/door/proc/SetSolid(is_solid)
    for(var/datum/door_piece/piece in pieces)
        piece.body.density = is_solid
    for(var/datum/door_piece/piece in pieces)
        for(var/mob/player/person in range(1, piece.body))
            person.CoverDoorChanged()

/obj/door/proc/SetOpaque(is_opaque)
    for(var/datum/door_piece/piece in pieces)
        piece.body.opacity = is_opaque

/obj/door/proc/SetLights(state)
    for(var/datum/door_piece/piece in pieces)
        piece.light.icon_state = "[piece.light_prefix][state]"

// No interface: only the lamp of the door, if it has one and still works.
/obj/door/proc/SetIdleLights()
    for(var/datum/door_piece/piece in pieces)
        piece.light.icon_state = (idle_light && !is_broken) ? "[piece.light_prefix][idle_light]" : "off"

// The distance to the nearest piece.
/obj/door/proc/Distance(atom/other)
    . = get_dist(src, other)
    for(var/datum/door_piece/piece in pieces)
        . = min(., get_dist(piece.body, other))

// The second piece of a wide door. It passes everything on to the door itself.
/obj/effect/door_part
    name = "Door"
    density = 1
    opacity = 1
    mouse_over_pointer = MOUSE_ACTIVE_POINTER
    var/tmp/obj/door/main

/obj/effect/door_part/ContextActions(mob/player/user)
    return main ? main.ContextActions(user) : list()

/obj/effect/door_part/DoContextAction(action, mob/player/user)
    if(main)
        main.DoContextAction(action, user)

// The door that stands on a tile with any of its pieces, or null.
/proc/DoorOn(turf/tile)
    if(!tile)
        return null
    var/obj/effect/door_part/part = locate() in tile
    if(part)
        return part.main
    return locate(/obj/door) in tile

// ---- Doors that are several tiles wide

// Place them once, on any tile of the opening: they find the others by
// themselves, side by side or one above the other.

// Its two halves part in the middle.
/obj/door/double
    name = "Door"
    // This picture shows both leaves and is only used in the map editor.
    icon = 'DoorDoubleMap.dmi'
    wide_icon = 'DoorDouble.dmi'
    wide_light_icon = 'DoorDoubleGlow.dmi'

/obj/door/double/locked
    name = "Door"
    icon_state = "map_locked"
    is_locked = 1

/obj/door/double/maintenance
    name = "Door"
    icon_state = "map_maintenance"
    is_in_maintenance = 1

/obj/door/double/alarm
    name = "Door"
    icon_state = "map_alarm"
    is_alarmed = 1

/obj/door/double/broken
    name = "Door"
    icon_state = "map_broken"
    is_broken = 1

// Parts like an upside-down Y: two parts slide sideways, one slides down.
// Seen from the side, only the two halves are visible.
/obj/door/three_part
    name = "Door"
    // This picture is only used in the map editor.
    icon = 'DoorThreeMap.dmi'
    wide_icon = 'DoorThree.dmi'
    wide_light_icon = 'DoorThreeGlow.dmi'

/obj/door/three_part/locked
    name = "Door"
    icon_state = "map_locked"
    is_locked = 1

/obj/door/three_part/maintenance
    name = "Door"
    icon_state = "map_maintenance"
    is_in_maintenance = 1

/obj/door/three_part/alarm
    name = "Door"
    icon_state = "map_alarm"
    is_alarmed = 1

/obj/door/three_part/broken
    name = "Door"
    icon_state = "map_broken"
    is_broken = 1

// Two doors in one: a pane of armored glass that parts sideways along a zigzag,
// and a metal door behind it that is cut diagonally and opens up and down. One
// opens after the other. The metal first splits, bumps back and lets the air out
// of its hydraulics, then it tears open. It closes without any of that.
/obj/door/security
    name = "Security door"
    // This picture is only used in the map editor.
    icon = 'DoorSecurityMap.dmi'
    wide_icon = 'DoorSecurity.dmi'
    wide_light_icon = 'DoorSecurityGlow.dmi'
    has_beam = 1
    // These fit the pictures in DoorSecurity.dmi: 9 frames of 1.2 and 22 of 0.8
    // for "opening", 16 frames of 1.2 for "closing".
    slide_time = 28.4
    close_time = 19.2
    gap_time = 23.6
    shut_time = 8
    build = "An Omni-Thermal Model 10, or OTX for short: a massive security door behind bulletproof, heat-resistant glass."

/obj/door/security/locked
    name = "Security door"
    icon_state = "map_locked"
    is_locked = 1

/obj/door/security/maintenance
    name = "Security door"
    icon_state = "map_maintenance"
    is_in_maintenance = 1

/obj/door/security/alarm
    name = "Security door"
    icon_state = "map_alarm"
    is_alarmed = 1

/obj/door/security/broken
    name = "Security door"
    icon_state = "map_broken"
    is_broken = 1

// A hangar door, three tiles wide. Its wheel turns by 90 degrees and lets the air
// out. Then the long side slides away smoothly, while the short one quivers for a
// moment before it gives way.
/obj/door/cargo
    name = "Cargo door"
    // This picture is only used in the map editor.
    icon = 'DoorCargoMap.dmi'
    wide_length = 3
    wide_icon = 'DoorCargo.dmi'
    wide_light_icon = 'DoorCargoGlow.dmi'
    has_middle_controls = 1
    // These fit the pictures in DoorCargo.dmi: 37 frames of 0.8 for "opening"
    // and 23 for "closing".
    slide_time = 29.6
    close_time = 18.4
    gap_time = 24
    shut_time = 11.2
    build = "A heavy cargo door, wide enough for a Mako."

/obj/door/cargo/locked
    name = "Cargo door"
    icon_state = "map_locked"
    is_locked = 1

/obj/door/cargo/maintenance
    name = "Cargo door"
    icon_state = "map_maintenance"
    is_in_maintenance = 1

/obj/door/cargo/alarm
    name = "Cargo door"
    icon_state = "map_alarm"
    is_alarmed = 1

/obj/door/cargo/broken
    name = "Cargo door"
    icon_state = "map_broken"
    is_broken = 1

/obj/effect/door_beam
    name = "door beam"
    density = 0
    mouse_opacity = 0
    plane = PEOPLE_PLANE

/obj/door/proc/FitIntoWideWall()
    var/turf/first = FirstTile(1, 0)
    if(!first)
        first = FirstTile(0, 1)
        if(first)
            is_sideways = 1
    // The door itself is always the leftmost or the lowest piece.
    if(first)
        loc = first
    icon = wide_icon
    idle_light = "lit"
    if(is_sideways)
        alarm_y = wide_length * 64 - 96
    else
        alarm_x = wide_length * 32 - 96
    var/list/prefixes
    if(wide_length == 3)
        prefixes = is_sideways ? list("lower_", "middle_", "upper_") : list("left_", "center_", "right_")
    else
        prefixes = is_sideways ? list("lower_", "upper_") : list("left_", "right_")
    for(var/i in 1 to wide_length)
        var/turf/tile = is_sideways ? locate(x, y + i - 1, z) : locate(x + i - 1, y, z)
        if(!tile)
            continue
        // Someone may have placed one door per tile. One is enough.
        for(var/obj/door/other in tile)
            if(other != src)
                del(other)
        var/obj/body = src
        if(i > 1)
            var/obj/effect/door_part/part = new(tile)
            part.main = src
            part.name = name
            part.icon = icon
            body = part
        AddPiece(body, prefixes[i], prefixes[i], wide_light_icon)
    if(has_beam && is_sideways)
        AddBeam()
    SetBodies("closed")
    RefreshLight()

// Hangs the beam above everyone who stands in the doorway.
/obj/door/proc/AddBeam()
    for(var/datum/door_piece/piece in pieces)
        var/obj/effect/door_beam/beam = new
        beam.icon = wide_icon
        beam.icon_state = "[piece.body_prefix]beam"
        beam.layer = DepthLayer(y) + 0.0005
        piece.body.vis_contents += beam

// The first tile of the opening in one direction, or null if the opening is not
// exactly as wide as the door with a wall at both ends.
/obj/door/proc/FirstTile(step_x, step_y)
    var/before = 0
    while(before < wide_length && !WallAt(-step_x * (before + 1), -step_y * (before + 1)))
        before++
    var/after = 0
    while(after < wide_length && !WallAt(step_x * (after + 1), step_y * (after + 1)))
        after++
    if(before + 1 + after != wide_length)
        return null
    return locate(x - step_x * before, y - step_y * before, z)

// Whether someone is at the part of the door that has the controls.
/obj/door/proc/IsAtControls(mob/player/user)
    if(!has_middle_controls || !pieces.len)
        return 1
    var/datum/door_piece/middle = pieces[round((pieces.len + 1) / 2)]
    return is_sideways ? user.y == middle.body.y : user.x == middle.body.x

// ---- The light

// Shows the light that fits the door's condition.
/obj/door/proc/RefreshLight()
    if(is_broken)
        desc = "[build] Its interface is dead, and nothing hums."
    else if(is_alarmed)
        desc = "[build] A red alarm flashes above it. Something must have gone wrong on the other side."
    else if(is_in_maintenance)
        desc = "[build] Its interface glows orange. Someone is working on its systems."
    else if(is_locked)
        desc = "[build] Its interface glows red. It is locked."
    else
        desc = "[build] Its interface glows green and hums quietly."
    for(var/datum/door_piece/piece in pieces)
        piece.body.desc = desc
    // A moving door takes care of its light once it is done.
    if(is_sliding || is_waking)
        return
    if(is_broken || is_open)
        FadeLight()
    else if(is_alarmed)
        ShowLight("alarm")
    else if(is_in_maintenance)
        ShowLight("orange")
    else
        ShowLight(is_locked ? "red" : "green")

// Bring the interface up with a glitch. Only the flare appears at once.
/obj/door/proc/ShowLight(look)
    if(shown_light == look)
        return
    shown_light = look
    var/my_change = ++glow_change
    if(look == "access")
        SetLights("access")
        return
    if(look != "alarm")
        ShowAlarmLight(0)
    SetLights("[look == "alarm" ? "red" : look]_in")
    spawn(DOOR_APPEAR_TIME)
        if(glow_change == my_change)
            SetLights(look)
            if(look == "alarm")
                ShowAlarmLight(1)

// The interface breaks up and disappears.
/obj/door/proc/FadeLight()
    if(!shown_light)
        SetIdleLights()
        return
    var/look = shown_light == "alarm" ? "red" : shown_light
    shown_light = null
    var/my_change = ++glow_change
    SetLights("[look]_out")
    ShowAlarmLight(0)
    spawn(DOOR_FADE_TIME)
        if(glow_change == my_change)
            SetIdleLights()

/obj/door/proc/ShowAlarmLight(is_on)
    if(!is_on)
        if(alarm_light)
            animate(alarm_light, alpha = 0, time = 3)
        return
    // A new one each time, so it starts together with the interface.
    if(alarm_light)
        vis_contents -= alarm_light
    alarm_light = new
    alarm_light.pixel_x = alarm_x
    alarm_light.pixel_y = alarm_y
    vis_contents += alarm_light
    animate(alarm_light, alpha = 255, time = 3)

// ---- Opening and closing

// The door works, but denies entry.
/obj/door/proc/IsShutOff()
    return is_locked || is_in_maintenance || is_alarmed

// An alarm closes an open door as soon as nobody stands in it.
/obj/door/proc/SealShut()
    spawn(0)
        while(is_alarmed && is_open && !is_broken)
            Close()
            sleep(10)

// Someone walks up to the door or pushes against it. The door needs a moment:
// its light flares up, and the halves move while it fades. It returns once the
// door is closed again.
/obj/door/proc/Approach(mob/player/user)
    if(is_open || is_sliding || is_waking || is_broken || user.is_ghosting || !IsAtControls(user))
        return
    if(IsShutOff())
        // An alarm flickers enough on its own.
        if(!is_alarmed && world.time >= next_deny)
            next_deny = world.time + DOOR_DENY_PAUSE
            for(var/datum/door_piece/piece in pieces)
                animate(piece.light, alpha = 90, time = 2)
                animate(alpha = 255, time = 3)
        return
    is_waking = 1
    ShowLight("access")
    spawn(DOOR_ACCESS_TIME)
        FadeLight()
        sleep(DOOR_FADE_LEAD)
        is_waking = 0
        // Its condition may have changed in the meantime.
        if(IsShutOff() || is_broken)
            RefreshLight()
        else
            Open()

// Opens at once, without the flare.
/obj/door/proc/Open()
    if(is_open || is_sliding)
        return
    is_sliding = 1
    SetBodies("opening")
    spawn(gap_time)
        SetSolid(0)
        SetOpaque(0)
    spawn(slide_time)
        SetBodies("open")
        is_open = 1
        is_sliding = 0
        RefreshLight()
        PlanToClose()
        if(is_alarmed)
            SealShut()

/obj/door/proc/Close()
    if(!is_open || is_sliding || is_broken || IsBlocked())
        return
    is_sliding = 1
    close_timer++
    // Nobody can slip in between any more.
    SetSolid(1)
    SetBodies("closing")
    spawn(shut_time)
        SetOpaque(1)
    spawn(close_time)
        SetBodies("closed")
        is_open = 0
        is_sliding = 0
        RefreshLight()

/obj/door/proc/IsBlocked()
    for(var/datum/door_piece/piece in pieces)
        for(var/atom/movable/thing in piece.body.loc)
            if(thing != piece.body && thing.density)
                return 1
    return 0

// A newer timer replaces an older one.
/obj/door/proc/PlanToClose()
    if(!closes_by_itself)
        return
    var/my_timer = ++close_timer
    spawn(DOOR_AUTO_CLOSE)
        while(is_open && close_timer == my_timer && IsBlocked())
            sleep(10)
        if(is_open && close_timer == my_timer)
            Close()

// ---- Right-click actions

/obj/door/ContextActions(mob/player/user)
    var/list/actions = is_open ? list("Close") : list("Open", "Knock")
    if(user.client && user.client.HasPower())
        actions += is_locked ? "Unlock" : "Lock"
        actions += is_in_maintenance ? "End maintenance" : "Maintain"
        actions += is_alarmed ? "End alarm" : "Raise alarm"
        actions += is_broken ? "Repair" : "Break"
    return actions

/obj/door/DoContextAction(action, mob/player/user)
    if(action in list("Lock", "Unlock", "Maintain", "End maintenance", "Raise alarm", "End alarm", "Break", "Repair"))
        AdminAction(action, user)
        return
    if(!user.loc || user.z != z || Distance(user) > 1)
        user.ChatLine("You can't reach the door from here.")
        return
    if(user.is_ghosting)
        user.ChatLine("Your hand passes right through the door.")
        return
    switch(action)
        if("Open")
            if(is_broken)
                user.ChatLine("The door doesn't react.")
            else if(!is_open && !IsAtControls(user))
                user.ChatLine("The controls are in the middle of the door.")
            else if(is_alarmed)
                user.ChatLine("A safety alarm has sealed the door.")
            else if(is_in_maintenance)
                user.ChatLine("Someone is working on the door's systems. It won't open.")
            else if(is_locked)
                user.ChatLine("The door is locked.")
            Approach(user)
        if("Close")
            if(is_broken)
                user.ChatLine("The door doesn't react.")
            else if(is_open && IsBlocked())
                user.ChatLine("Something is in the way of the door.")
            else
                Close()
        if("Knock")
            Knock(user)

// Admins can change a door from any distance.
/obj/door/proc/AdminAction(action, mob/player/user)
    if(!user.client || !user.client.HasPower())
        return
    switch(action)
        if("Lock")
            is_locked = 1
        if("Unlock")
            is_locked = 0
        if("Maintain")
            is_in_maintenance = 1
        if("End maintenance")
            is_in_maintenance = 0
        if("Raise alarm")
            is_alarmed = 1
            SealShut()
        if("End alarm")
            is_alarmed = 0
        if("Break")
            is_broken = 1
        if("Repair")
            is_broken = 0
            if(is_open)
                PlanToClose()
                SealShut()
    RefreshLight()
    user.client.LogAdmin("used [action] on the door at [x], [y], [z]")

/obj/door/proc/Knock(mob/player/user)
    if(is_open || world.time < next_knock)
        return
    next_knock = world.time + KNOCK_PAUSE
    // People who see it know who it is. Everyone else near the door only hears it.
    var/list/within_earshot = hearers(TALK_RANGE, src)
    for(var/mob/player/listener in world)
        if(!listener.client)
            continue
        if(listener == user || listener.CanSee(user))
            listener.ChatLine("[user.NameMarkup()] <i>knocks on the door.</i>")
        else if(listener in within_earshot)
            listener.ChatLine("<i>Someone knocks on the door.</i>")
