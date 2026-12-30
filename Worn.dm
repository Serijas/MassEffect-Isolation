// Everything that a character wears, its hair and its eyes. Included by Combat.dm.
//
// The lists that can be changed freely are in files of their own:
//
//   Hairstyles.dm   hairstyles
//   Eyes.dm         eyes
//   Special.dm      what only one race has: tattoos, crests, plates and so on
//   Outfits.dm      outfits, things for the face and the head
//   Armor.dm        armor and helmets
//
// An OUTFIT is a bag with pockets that is worn over the whole body, in the slot that was called
// Rig before (Serijas). Everything worn has its picture for the floor and the panel in
// Clothes.dmi. On a body, it is shown from worn\<race>.dmi: one state for each look and sex, such
// as "cap_female", drawn for the 64 x 128 pixels of the body. Taller and wider bodies stretch it.
// Hair and eyes are the same in hair\<race>.dmi and eyes\<race>.dmi, only that the game gives
// them the color the player chose.
//
// Tools\draw_clothes.py, draw_hair.py and draw_eyes.py draw these pictures. They only add what is
// missing, so nothing that was painted by hand is lost.
//
// CheckCustomization() writes into the log at every start what is missing or misspelled.

// The grid of every outfit. BodyWindow.html gets it from here, too.
#define OUTFIT_W 6
#define OUTFIT_H 2

/obj/item
    // Everyone can choose it in the Outfitter, for nothing.
    var/in_outfitter = 0
    // The background whose character wears it at the start, see BackgroundTexts().
    var/for_background = ""
    // In credits, for armor and helmets in the Loadout. Without a price it is not sold.
    var/price = 0
    // What it does to the hair below it: "" nothing, "top" only what is below a hat stays, "all".
    var/hides_hair = ""

/obj/item/bag/outfit
    name = "Outfit"
    desc = "Something to wear."
    icon = 'Clothes.dmi'
    icon_state = "plain_clothes"
    fits = "outfit"
    grid_w = 2
    grid_h = 2
    bag_w = OUTFIT_W
    bag_h = OUTFIT_H

/obj/item/bag/outfit/Restored()
    ..()
    // The name of the slot in older saves.
    if(worn_slot == "rig")
        worn_slot = "outfit"

/obj/item/clothing
    icon = 'Clothes.dmi'

#include "Hairstyles.dm"
#include "Eyes.dm"
#include "Special.dm"
#include "Outfits.dm"
#include "Armor.dm"

// ---- Worn

// The picture files of a race. Someone without any wears nothing that can be seen.
/proc/WornFile(race)
    var/static/list/files = list(
        "Human" = 'worn/human.dmi',
        "Asari" = 'worn/asari.dmi',
        "Turian" = 'worn/turian.dmi',
        "Krogan" = 'worn/krogan.dmi',
        "Salarian" = 'worn/salarian.dmi',
        "Quarian" = 'worn/quarian.dmi')
    return files[race]

// The state of a look for this body, or null if it was never drawn.
/proc/WornState(look, race, sex)
    var/static/list/states = list()
    if(!states[race])
        states[race] = WornFile(race) ? icon_states(WornFile(race)) : list()
    var/state = "[look]_[lowertext(sex)]"
    return look && (state in states[race]) ? state : null

// A worn thing on a body of this height and width: list(picture file, state).
/proc/WornPicture(look, race, sex, height, width)
    var/static/list/made = list()
    var/state = WornState(look, race, sex)
    if(!state)
        return null
    if(!height && !width)
        return list(WornFile(race), state)
    var/id = "[race] [state] [height] [width]"
    if(!made[id])
        made[id] = fcopy_rsc(StretchedIcon(WornFile(race), state, "[lowertext(race)]_[lowertext(sex)]", height, width))
    return list(made[id], "")

// The look a thing has when it is worn, or "" if nobody sees it.
/obj/item/proc/WornLook()
    return icon == 'Clothes.dmi' ? icon_state : ""

/mob/player
    // What is drawn over the body right now, and what it was made for.
    var/tmp/list/shown_clothes
    var/tmp/clothes_shown_for = ""
    // The outfit of the background is only given once, also in a Universe.
    var/was_dressed = 0

// The slots that can be seen, from the bottom to the top.
/proc/ClothesSlots()
    var/static/list/slots = list("outfit", "armor", "face", "head")
    return slots

// Draws what is worn. Called by RefreshGear(), and by ShowLooks() because the parts of the body
// have to stay below. Does nothing if nothing has changed.
/mob/player/proc/ShowClothes(is_forced = 0)
    // What belongs to the body lies below everything, the eyes on top of it. The hair lies over the
    // outfit and the armor, and below what is on the face and the head.
    var/list/chosen = list()
    var/list/looks_worn = list()
    var/shown_for = "[race] [sex] [body_height] [body_width]"
    for(var/kind in StyleKinds(race))
        chosen[kind] = ChosenStyle(kind, looks, race, sex)
        shown_for += " [chosen[kind]]"
        if(kind != "hair")
            looks_worn += kind
    var/hidden = ""
    for(var/slot in ClothesSlots())
        if(slot == "face")
            looks_worn += "hair"
        var/obj/item/thing = Worn(slot)
        var/look = thing ? thing.WornLook() : ""
        if(WornState(look, race, sex))
            looks_worn += look
            if(hidden != "all" && thing.hides_hair)
                hidden = thing.hides_hair
    shown_for += " [hidden] [jointext(looks_worn, " ")]"
    if(shown_for == clothes_shown_for && !is_forced)
        return
    clothes_shown_for = shown_for
    if(shown_clothes)
        overlays -= shown_clothes
    shown_clothes = list()
    for(var/look in looks_worn)
        var/is_style = (look in chosen)
        var/list/soft = is_style ? SoftPicture(look, chosen[look], race, sex, body_height, body_width, hidden) : null
        var/list/drawn = soft ? soft : is_style ? StylePicture(look, chosen[look], race, sex, body_height, body_width, hidden) : WornPicture(look, race, sex, body_height, body_width)
        if(!drawn)
            continue
        var/image/picture = image(drawn[1], drawn[2])
        if(is_style && !soft)
            picture.color = StyleMatrix(look, chosen[look], race, sex)
        // Not in the color of the skin.
        picture.appearance_flags = RESET_COLOR
        shown_clothes += picture
    overlays += shown_clothes
    RenewFadedCopies()

// ---- Hair, eyes and Special. All are a STYLE of a kind, such as "hair", "eyes" or "krogan_plates":
// a picture from a list, in any color. A character keeps them among its looks as
// "picture#RRGGBB", for example looks["hair"] = "bob#4A3222". The color stays, even while the head
// is bald.

// From the bottom to the top, of one race or of all.
/proc/StyleKinds(race)
    var/list/kinds = list()
    var/list/specials = Specials()
    for(var/kind in specials)
        if(!race || specials[kind]["race"] == race)
            kinds += kind
    return kinds + list("eyes", "hair")

/proc/AllStyles(kind)
    var/list/special = Specials()[kind]
    if(special)
        var/list/one_race = list()
        one_race[special["race"]] = special["styles"]
        return one_race
    return kind == "eyes" ? EyeShapes() : Hairstyles()

// Name = picture. A list is for one body like "Human Male", or for all bodies of a race.
/proc/StyleList(kind, race, sex)
    var/list/all = AllStyles(kind)
    return all["[race] [sex]"] || all[race]

/proc/FirstColor(kind, race)
    var/list/special = Specials()[kind]
    if(special)
        return special["color"]
    return kind == "eyes" ? FirstEyeColor(race) : FirstHairColor()

/proc/StyleFile(kind, race)
    var/list/special = Specials()[kind]
    if(special)
        return special["race"] == race ? special["file"] : null
    return kind == "eyes" ? EyeFile(race) : HairFile(race)

/proc/CleanStyle(raw)
    var/static/regex/parts = regex(@"^\w{0,40}#[0-9A-Fa-f]{6}$")
    return istext(raw) && parts.Find(raw) ? raw : ""

// What a character has. Without a choice, or with a style that is not in the list any more, it is
// the first one of the list.
/proc/ChosenStyle(kind, list/looks, race, sex)
    var/chosen = looks ? looks[kind] : null
    var/list/shapes = StyleList(kind, race, sex)
    if(!length(shapes))
        return null
    var/list/parts = length(chosen) ? splittext(chosen, "#") : list(null, copytext(FirstColor(kind, race), 2))
    for(var/name in shapes)
        if(shapes[name] == parts[1])
            return chosen
    return "[shapes[shapes[1]]]#[parts[2]]"

// The state in the picture file, or null for a bald head and for a style that is not in the
// list of this body any more.
/proc/StyleState(kind, chosen, race, sex)
    if(!length(chosen))
        return null
    var/style = splittext(chosen, "#")[1]
    var/list/styles = StyleList(kind, race, sex)
    if(!length(style) || !styles || !StyleFile(kind, race))
        return null
    for(var/name in styles)
        if(styles[name] == style)
            var/state = "[style]_[lowertext(sex)]"
            return (state in StyleStates(kind, race)) ? state : null
    return null

/proc/StyleStates(kind, race)
    var/static/list/known = list()
    var/id = "[kind] [race]"
    if(!known[id])
        known[id] = StyleFile(kind, race) ? icon_states(StyleFile(kind, race)) : list()
    return known[id]

// Black hair gets a little lighter, or its strands could not be seen. BodyWindow.html does the same.
/proc/StyleColor(kind, chosen)
    var/color = "#[splittext(chosen, "#")[2]]"
    var/brightness = Brightness(color)
    return kind == "hair" && brightness < 34 ? MixColors(color, "#FFFFFF", (34 - brightness) / (255 - brightness)) : color

/proc/StyleMatrix(kind, chosen, race, sex)
    return ToneMatrix(StyleState(kind, chosen, race, sex), StyleColor(kind, chosen), StyleFile(kind, race))

// Like WornPicture(). Under a hat, all hair above its edge is left out.
/proc/StylePicture(kind, chosen, race, sex, height, width, hidden)
    var/static/list/made = list()
    var/state = StyleState(kind, chosen, race, sex)
    if(kind != "hair")
        hidden = ""
    if(!state || hidden == "all")
        return null
    var/file = StyleFile(kind, race)
    if(!height && !width && !hidden)
        return list(file, state)
    var/id = "[kind] [race] [state] [height] [width] [hidden]"
    if(!made[id])
        var/icon/drawn = icon(file, state)
        if(hidden)
            drawn.DrawBox(null, 1, drawn.Height() - HatRow(race, sex) + 1, drawn.Width(), drawn.Height())
        made[id] = fcopy_rsc(StretchedIcon(drawn, "", "[lowertext(race)]_[lowertext(sex)]", height, width))
    return list(made[id], "")

// Half transparent pixels turn solid and dark when BYOND colors a picture with a matrix. A style
// that has any, like a glow, is colored here instead, once for each color. Null for all others.
/proc/SoftPicture(kind, chosen, race, sex, height, width, hidden)
    var/static/list/made = list()
    var/state = StyleState(kind, chosen, race, sex)
    if(!state || !DrawnTone(state, StyleFile(kind, race))["soft"])
        return null
    var/list/drawn = StylePicture(kind, chosen, race, sex, height, width, hidden)
    if(!drawn)
        return null
    var/id = "[kind] [race] [state] [StyleColor(kind, chosen)] [height] [width] [kind == "hair" ? hidden : ""]"
    if(!made[id])
        var/icon/colored = icon(drawn[1], drawn[2])
        colored.MapColors(arglist(StyleMatrix(kind, chosen, race, sex)))
        made[id] = fcopy_rsc(colored)
    return list(made[id], "")

// ---- Hair, eyes and Special in the character creator

// Name, picture and color for every style of this body, in the order of the list.
/proc/CreatorStyles(kind, race, sex)
    var/list/result = list()
    var/list/styles = StyleList(kind, race, sex)
    for(var/name in styles)
        var/state = StyleState(kind, "[styles[name]]#000000", race, sex)
        // A misspelled one is not offered. The log names it.
        if(styles[name] && !state)
            continue
        var/list/style = list("name" = name, "id" = styles[name])
        if(state)
            var/list/sides = list()
            for(var/direction in list(SOUTH, WEST, NORTH, EAST))
                sides += StylePictureName(kind, race, state, direction)
            style["sides"] = sides
            style["drawn"] = DrawnTone(state, StyleFile(kind, race))
        result += list(style)
    return result

/proc/StylePictureName(kind, race, state, direction)
    var/static/list/fingerprints = list()
    var/id = "style_[kind]_[lowertext(race)]"
    if(!fingerprints[id])
        fingerprints[id] = copytext(md5(StyleFile(kind, race)), 1, 9)
    return "[id]_[state]_[direction]_[fingerprints[id]].png"

/client
    // The races whose hair, eyes and Special this player's computer has already.
    var/tmp/list/sent_styles = list()

/client/proc/SendStylePictures(race, is_again = 0)
    var/static/list/pictures = list()
    if((race in sent_styles) && !is_again)
        return
    sent_styles |= race
    if(!pictures[race])
        var/list/made = list()
        for(var/kind in StyleKinds(race))
            for(var/state in StyleStates(kind, race))
                for(var/direction in list(SOUTH, WEST, NORTH, EAST))
                    made[StylePictureName(kind, race, state, direction)] = fcopy_rsc(icon(StyleFile(kind, race), state, direction, 1, 0))
        pictures[race] = made
    var/list/files = pictures[race]
    for(var/file_name in files)
        src << browse_rsc(files[file_name], file_name)

// The selectors and switches of a race for the page, in the order of Special.dm.
/proc/CreatorSpecials(race)
    var/list/result = list()
    var/list/specials = Specials()
    for(var/kind in specials)
        if(specials[kind]["race"] == race)
            result += list(list("kind" = kind, "name" = specials[kind]["name"]))
    var/list/switches = SpecialSwitches()
    for(var/kind in switches)
        if(switches[kind]["race"] != race)
            continue
        var/list/choices = list()
        for(var/name in switches[kind]["choices"])
            choices += list(list("name" = name, "id" = switches[kind]["choices"][name]))
        result += list(list("kind" = kind, "name" = switches[kind]["name"], "choices" = choices))
    return result

// The choice of a switch, always one that is in the list.
/proc/SwitchChoice(kind, list/looks)
    var/list/choices = SpecialSwitches()[kind]["choices"]
    for(var/name in choices)
        if(looks && looks[kind] == choices[name])
            return choices[name]
    return choices[choices[1]]

// The part of a body where something else always lies over the skin, or null. A body of plates and
// skin has the tone of the skin only beside the plates.
/proc/SkinCover(body, direction)
    var/list/specials = Specials()
    for(var/kind in specials)
        var/list/special = specials[kind]
        if(!special["covers"] || findtext(body, "[lowertext(special["race"])]_") != 1)
            continue
        var/state = "[special["styles"][special["styles"][1]]]_[splittext(body, "_")[2]]"
        if(state in StyleStates(kind, special["race"]))
            return icon(special["file"], state, direction, 1, 0)
    return null

// ---- What is missing. Runs once at the start and changes nothing.

/proc/CheckCustomization()
    var/list/problems = list()
    var/list/bodies = PlayableBodies()
    // Clothes and armor
    var/list/on_floor = icon_states('Clothes.dmi')
    var/list/backgrounds = RaceBackgrounds()
    var/list/dressed = list()
    for(var/path in typesof(/obj/item/bag/outfit) + typesof(/obj/item/clothing) + typesof(/obj/item/armor))
        var/obj/item/thing = path
        var/background = initial(thing.for_background)
        if(!initial(thing.in_outfitter) && !background && !initial(thing.price))
            continue
        var/look = initial(thing.icon_state)
        if(!(look in on_floor))
            problems += "[initial(thing.name)]: Clothes.dmi has no picture \"[look]\"."
        var/list/missing = list()
        var/count = 0
        var/found = 0
        for(var/race in CreatorRaces())
            if(background && !(background in backgrounds[race]))
                continue
            for(var/sex in bodies[race])
                count++
                if(WornState(look, race, sex))
                    found++
                else
                    missing += "[look]_[lowertext(sex)] in worn\\[lowertext(race)].dmi"
        if(background)
            if(!count)
                problems += "[initial(thing.name)]: no race has the background \"[background]\"."
            else if(dressed[background])
                problems += "The background \"[background]\" has two outfits: [dressed[background]] and [initial(thing.name)]."
            dressed[background] = initial(thing.name)
        // Drawn for some races only is fine in the Outfitter.
        if(count && (!found || (missing.len && !initial(thing.in_outfitter))))
            problems += "[initial(thing.name)]: no picture [jointext(missing, ", ")]."
    for(var/race in backgrounds)
        for(var/background in backgrounds[race])
            if(!dressed[background])
                problems += "The background \"[background]\" has no outfit."
    // Hair, eyes and Special
    for(var/kind in StyleKinds())
        var/list/all = AllStyles(kind)
        var/list/special = Specials()[kind]
        var/what = special ? special["name"] : kind == "eyes" ? "Eyes" : "Hairstyle"
        for(var/body in all)
            var/list/parts = splittext(body, " ")
            var/race = parts[1]
            if(!(race in bodies) || parts.len > 2 || (parts.len == 2 && !(parts[2] in bodies[race])))
                problems += "[what]: there is no body \"[body]\"."
                continue
            if(!StyleFile(kind, race))
                problems += "[what]: there is no file for [race]."
                continue
            for(var/name in all[body])
                var/style = all[body][name]
                for(var/sex in parts.len == 2 ? list(parts[2]) : bodies[race])
                    if(style && !("[style]_[lowertext(sex)]" in StyleStates(kind, race)))
                        problems += "[what] [name]: no picture [style]_[lowertext(sex)] in [replacetext("[StyleFile(kind, race)]", "/", "\\")]."
    for(var/race in bodies)
        for(var/sex in bodies[race])
            if(!length(StyleList("eyes", race, sex)))
                problems += "Eyes: [race] [sex] has none in the list."
    for(var/problem in problems)
        world.log << "CUSTOMIZATION: [problem]"
    if(!problems.len)
        world.log << "Hairstyles, eyes, Special, outfits and armor: everything has its pictures."
    return problems
