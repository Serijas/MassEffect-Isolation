// The five characters of a player. Included by Character.dm. CharacterSlots.html shows
// them on the title screen, as data chips that are plugged into the panel.
//
// "Character Creator" in the panel shows and hides the chips. The selected one is the
// character that "Ready" takes into the round. An empty one starts a new character, and
// "Edit" opens the creator for exactly that one. Each character has a file of its own,
// with everything that belongs to it: Paragon and Renegade, Competency, skills and looks.

#define CHARACTER_SLOTS 5
// Width and height of a head cut out of Bodies.dmi, in drawn pixels.
#define HEAD_SIZE 32
// Rows above a head with hair.
#define HAIR_ROOM 3

/client
    var/tmp/slots_shown = 0
    // The character in each slot, or null. "character" is the selected one.
    var/tmp/list/characters = new /list(CHARACTER_SLOTS)
    // A new character only gets into its slot with the first change. Until then,
    // kept_slot still knows the one that was selected before.
    var/tmp/character_slot = 1
    var/tmp/kept_slot = 1
    // Pictures of heads that this player's computer has already.
    var/tmp/list/sent_heads = list()

// ---- Loading and selecting

/client/proc/SelectedSlotPath()
    return IsGuestAccount(key) ? null : "data/players/[ckey]/selected_slot.txt"

// Reads all characters and selects the one from last time.
/client/proc/LoadCharacter()
    for(var/number in 1 to CHARACTER_SLOTS)
        characters[number] = ReadCharacter(number)
    var/path = SelectedSlotPath()
    var/number = path && fexists(path) ? text2num(file2text(path)) : 1
    if(!IsCharacterSlot(number) || !characters[number])
        number = FirstCharacter()
    SelectSlot(number)

/proc/IsCharacterSlot(number)
    return isnum(number) && number == round(number) && number >= 1 && number <= CHARACTER_SLOTS

// The first slot with a character, or the first one if all are empty.
/client/proc/FirstCharacter()
    for(var/number in 1 to CHARACTER_SLOTS)
        if(characters[number])
            return number
    return 1

// An empty slot gets a new character, which is not in it yet.
/client/proc/SelectSlot(number)
    character_slot = number
    character = characters[number] || new /datum/character
    if(characters[number])
        RememberSlot()
    SendSlots()

/client/proc/RememberSlot()
    if(kept_slot == character_slot)
        return
    kept_slot = character_slot
    var/path = SelectedSlotPath()
    if(path)
        fdel(path)
        text2file("[character_slot]", path)

// With its first change, a new character moves into its slot.
/client/proc/KeepCharacter()
    characters[character_slot] = character
    RememberSlot()
    SendSlots()

// The creator closed, and nothing was changed in a new character: back to the one before.
/client/proc/ForgetNewCharacter()
    if(character && !characters[character_slot] && characters[kept_slot])
        SelectSlot(kept_slot)

// ---- The chips on the title screen

// Adds them to a page that fills the game window.
/proc/WithSlots(page)
    return replacetext(page, "</body>", "[file2text('CharacterSlots.html')]</body>")

/client/proc/ToggleSlots()
    // A click on the panel has just closed the creator. That is enough for one click.
    if(slots_shown && (creator_loaded || world.time - creator_closed < 5))
        LeaveCreator()
        return
    if(slots_shown)
        slots_shown = 0
        SendSlots()
    else
        ShowSlots()

/client/proc/ShowSlots()
    if(!istype(mob, /mob/lobby))
        return
    if(!character)
        LoadCharacter()
    slots_shown = 1
    SendSlots()

/client/proc/SendSlots()
    if(!title_ready || !character)
        return
    var/list/sticks = list()
    for(var/number in 1 to CHARACTER_SLOTS)
        var/datum/character/one = characters[number]
        // Two brackets, or an empty slot would vanish from the list.
        sticks[++sticks.len] = one ? list("name" = one.name, "race" = one.race, "class" = one.combat_class, "background" = one.background || "Not chosen", "head" = SendHead(one)) : null
    var/mob/lobby/lobby = mob
    src << output(list2params(list(json_encode(list(
        "is_shown" = slots_shown && istype(lobby),
        "is_locked" = istype(lobby) && lobby.is_ready,
        "selected" = characters[character_slot] ? character_slot : 0,
        "sticks" = sticks)))), "titlebrowser:setSlots")

/client/proc/HandleSlot(action, number)
    if(!istype(mob, /mob/lobby) || !IsCharacterSlot(number))
        return
    if(!character)
        LoadCharacter()
    // The click has closed the creator. Its last changes belong to the old character.
    if(!FinishCreator())
        return
    var/mob/lobby/lobby = mob
    if(lobby.is_ready && !(action == "edit" && number == character_slot))
        CreatorMessage("You are ready. Press Cancel Ready first.")
        return
    switch(action)
        if("select")
            if(characters[number])
                SelectSlot(number)
        if("new")
            if(!characters[number])
                SelectSlot(number)
                ShowCreator()
        if("edit")
            if(characters[number])
                if(number != character_slot)
                    SelectSlot(number)
                ShowCreator()
        if("delete")
            DeleteCharacter(number)

// The page has asked already.
/client/proc/DeleteCharacter(number)
    if(!characters[number])
        return
    var/path = CharacterPath(number)
    if(path)
        fdel(path)
    characters[number] = null
    if(number == character_slot)
        SelectSlot(FirstCharacter())
    else
        SendSlots()

// ---- Heads

// Sends the pictures of a head. Returns how many times larger than drawn it is shown, and
// from the bottom to the top each picture with its color, like ShowLooks() in SkinTone.dm.
/client/proc/SendHead(datum/character/one)
    var/body = "[lowertext(one.race)]_[lowertext(one.sex)]"
    var/list/layers = list()
    // Room for the hair above the head.
    var/above = StyleState("hair", one.looks["hair"], one.race, one.sex) ? HAIR_ROOM : 0
    for(var/part in list("skin") + BodyParts())
        var/list/states = PartStates(body, part)
        var/list/numbers = ReadLook(one.looks[part])
        var/pattern = IsOptionalPart(part) ? numbers[3] : 1
        if(pattern < 1 || pattern > states.len)
            continue
        var/state = states[pattern]
        var/file_name = SendHeadPicture(body, state, 'Bodies.dmi', above, BodyPictureName(state, SOUTH))
        layers[++layers.len] = list("file" = file_name, "matrix" = ToneMatrix(state, LookColor(one.race, part, one.looks[part])))
    for(var/kind in StyleKinds(one.race))
        var/chosen = ChosenStyle(kind, one.looks, one.race, one.sex)
        var/state = StyleState(kind, chosen, one.race, one.sex)
        if(state)
            var/file_name = SendHeadPicture(body, state, StyleFile(kind, one.race), above, StylePictureName(kind, one.race, state, SOUTH))
            layers[++layers.len] = list("file" = file_name, "matrix" = StyleMatrix(kind, chosen, one.race, one.sex))
    var/list/place = HeadPlace(body)
    return list("size" = place[2], "layers" = layers)

/client/proc/SendHeadPicture(body, state, file, above, name)
    . = "head[above]_[name]"
    if(!(. in sent_heads))
        src << browse_rsc(HeadPicture(body, state, file, above), .)
        sent_heads += .

/proc/HeadPicture(body, state, file, above)
    var/static/list/pictures = list()
    var/id = "[file] [state] [above]"
    if(!pictures[id])
        var/icon/picture = icon(file, state, SOUTH, 1, 0)
        var/list/place = HeadPlace(body)
        var/left = round((picture.Width() - HEAD_SIZE) / 2) + 1
        var/top = place[1] + above
        picture.Crop(left, top - HEAD_SIZE + 1, left + HEAD_SIZE - 1, top)
        pictures[id] = fcopy_rsc(picture)
    return pictures[id]

// Where the head ends at the top, and how large it is shown: a krogan fills the round
// window sooner than a human. Measured, so a redrawn body works at once.
/proc/HeadPlace(body)
    var/static/list/known = list()
    if(known[body])
        return known[body]
    var/icon/picture = icon('Bodies.dmi', body, SOUTH, 1, 0)
    var/top = picture.Height()
    while(top > HEAD_SIZE && !HeadWidth(picture, top))
        top--
    known[body] = list(top, HeadWidth(picture, top - 10) > 20 ? 2 : 3)
    return known[body]

/proc/HeadWidth(icon/picture, y)
    var/width = 0
    for(var/x in 1 to picture.Width())
        if(picture.GetPixel(x, y))
            width++
    return width
