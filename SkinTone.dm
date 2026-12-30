// Colors for bodies and for everything drawn on them. Included by Bodies.dm.
//
// A body is drawn once, in any one skin color. The game measures that color in
// Bodies.dmi and gives every pixel a new color that is as much lighter or darker
// than the chosen tone as it was drawn. Shadows stay shadows, whatever the tone.
// Nothing is measured by hand: a redrawn body works as soon as it is exported.
//
// PARTS: whatever needs a color of its own is a state of its own in Bodies.dmi,
// named like the body with an ending. It is laid over the body, so it needs the
// same size, the same four directions, and shows only that part at its place:
//
//   krogan_male_plates     plates     always there, like the skin
//   salarian_male_belly    belly      always there, like the skin
//   asari_female_crest     crest      always there, like the skin
//   asari_female_mask      mask       coloring of the face, the player's choice
//   asari_female_tattoo    tattoo     the player's choice, over everything else
//
// Every race can have every part. The character creator shows sliders for the
// parts it finds. More masks and tattoos to choose from: asari_female_tattoo2,
// asari_female_tattoo3 and so on, without a gap. Half transparent pixels work.
//
// A LOOK is the player's choice for one part, as text: "shade,tint/pattern".
// Shade and tint are places from 0 to 100 in the table of the race, so nobody can
// get a color that is not in there. Without them the part looks as it was drawn.
// The pattern is the number of the mask or tattoo, without one there is none.
//
// EVERYTHING ELSE that is laid over a body (hair, eyes, clothes) needs
// appearance_flags = RESET_COLOR, or it takes on the color of the skin too.

// From the bottom to the top.
/proc/BodyParts()
    var/static/list/parts = list("belly", "mask", "plates", "crest", "tattoo")
    return parts

/proc/IsOptionalPart(part)
    return part == "mask" || part == "tattoo"

// Each row is one tint, from its darkest to its lightest shade. Everything in
// between is mixed, also between two rows. Add, change or remove rows freely.
// A part without a table of its own uses the one of the race.
/proc/ToneTable(race, part)
    var/static/list/tables = list(
        "Human" = list(
            list("#5B3932", "#835448", "#AC7262", "#CF9585", "#DCA899"),
            list("#5C3A2C", "#865741", "#B1775B", "#D29B7F", "#DFAD94"),
            list("#5F3C26", "#8A5A3A", "#B67C53", "#D7A177", "#E3B38C")),
        "Asari" = list(
            list("#726A94", "#8077A0", "#8D84AD", "#9990B8", "#A59CC2"),
            list("#735EB4", "#7F69BF", "#8B74CA", "#967FD2", "#9F8AD8"),
            list("#3C71B5", "#467EC1", "#4F8BCD", "#5B96D6", "#68A1DC"),
            list("#2F8395", "#388FA1", "#419CAC", "#4CA7B6", "#5AB1BE")),
        "Asari crest" = list(
            list("#232427", "#54565C", "#8E9096", "#C2C3C8", "#EFEFF1"),
            list("#2B1218", "#5A2A34", "#8C4B56", "#B98088", "#E0BEC1"),
            list("#2E2452", "#5A479A", "#8B74CC", "#B3A0E4", "#DCD2F6"),
            list("#14284F", "#2A5597", "#4C8BD0", "#82B5E8", "#C4DFF7"),
            list("#0F3640", "#1F6A78", "#3C9EAA", "#74C6CC", "#BFE8E8"),
            list("#17382F", "#2F6B58", "#559C82", "#8CC4AC", "#CCE8DA")),
        "Turian" = list(
            list("#4B443F", "#5B534D", "#6C625B", "#7C726A", "#8D8179"),
            list("#513728", "#624531", "#74533A", "#846246", "#957153"),
            list("#592E22", "#6B3A2C", "#7D4736", "#8E5745", "#9F6654"),
            list("#583D22", "#6B4C2D", "#7D5B37", "#8F6B46", "#A07B55")),
        "Krogan" = list(
            list("#47291B", "#5C3825", "#714630", "#84563A", "#98684A"),
            list("#4B3320", "#61452C", "#775738", "#8C6944", "#A17E56"),
            list("#3D3E22", "#50502F", "#63633E", "#77764F", "#8B8A62"),
            list("#263A2B", "#334B39", "#405C49", "#506E5A", "#63826C"),
            list("#3A3C40", "#4D4F55", "#61646A", "#767980", "#8D8F96"),
            list("#25324B", "#324261", "#405375", "#506589", "#647A9E")),
        "Krogan plates" = list(
            list("#2B0B08", "#551711", "#82291C", "#A5412F", "#BE6450"),
            list("#2A150A", "#5B3118", "#8F532C", "#B37748", "#CF9C70"),
            list("#33260F", "#6B5229", "#A38250", "#C9AD7C", "#E9DABC"),
            list("#1B2110", "#3B4624", "#626F40", "#909C6B", "#C5CDA8"),
            list("#17181B", "#35373C", "#5C5F66", "#8C9098", "#C3C6CC"),
            list("#101A30", "#22375E", "#3B5B91", "#6A89B8", "#ABBFDC")),
        "Salarian" = list(
            list("#3A3C46", "#4F525D", "#676A75", "#7F828D", "#979AA5"),
            list("#304355", "#425A6F", "#57728A", "#6F8BA1", "#88A3B7"),
            list("#29542E", "#3A713D", "#4D8F4E", "#66A863", "#82BF7B"),
            list("#59462D", "#776041", "#977C57", "#B1966F", "#C8AE87"),
            list("#64251D", "#843429", "#A54537", "#BE5E4F", "#D27B6C")),
        // Masks and tattoos of every race.
        "Paint" = list(
            list("#1B1B1E", "#4A4A50", "#86868E", "#BEBEC6", "#F2F2F4"),
            list("#30080E", "#6E1620", "#A92C38", "#D26A72", "#F0B8BC"),
            list("#33170A", "#743613", "#B8601F", "#DE9A58", "#F5D3AE"),
            list("#332A08", "#74600F", "#B99C22", "#DEC862", "#F5EBB8"),
            list("#10280F", "#28592A", "#479149", "#83BF83", "#C6E4C4"),
            list("#0A2C30", "#17616A", "#2E9AA4", "#6EC6CC", "#BCE7E9"),
            list("#0E1F42", "#214588", "#3F74C4", "#7FA8E0", "#C2D7F4"),
            list("#22133F", "#4C2F86", "#7F58BF", "#AE92DB", "#DACDF1"),
            list("#35102A", "#742A5E", "#B44E92", "#DA8CBF", "#F3CAE3")),
        "Quarian" = list(
            list("#7A4A62", "#9A6480", "#BC82A0", "#D09AB4", "#DEB0C6"),
            list("#5A4672", "#75608F", "#917BAB", "#AB97C2", "#C0AFD3"),
            list("#4A5270", "#626B8B", "#7D86A5", "#98A0BC", "#B0B7CE")))
    if(IsOptionalPart(part))
        return tables["Paint"]
    return tables["[race] [part]"] || tables[race]

// ---- From a look to a color

// Shade, tint and pattern. Shade and tint are null for "as drawn".
/proc/ReadLook(look)
    var/static/regex/numbers = regex(@"^((\d{1,3}),(\d{1,3}))?(/(\d{1,2}))?$")
    if(!istext(look) || !length(look) || !numbers.Find(look))
        return list(null, null, 0)
    var/pattern = length(numbers.group[5]) ? text2num(numbers.group[5]) : 0
    if(!length(numbers.group[1]))
        return list(null, null, pattern)
    return list(min(text2num(numbers.group[2]), 100), min(text2num(numbers.group[3]), 100), pattern)

/proc/CleanLook(look)
    var/list/numbers = ReadLook(look)
    var/tone = isnull(numbers[1]) ? "" : "[numbers[1]],[numbers[2]]"
    return numbers[3] ? "[tone]/[numbers[3]]" : tone

// The looks of all parts of a character, whatever a page or a file says.
/proc/CleanLooks(list/looks)
    var/list/result = list()
    for(var/part in list("skin") + BodyParts())
        var/look = istype(looks, /list) ? CleanLook(looks[part]) : ""
        if(look)
            result[part] = look
    // Hair, eyes and Special have any color, see Worn.dm.
    for(var/kind in StyleKinds())
        var/style = istype(looks, /list) ? CleanStyle(looks[kind]) : ""
        if(style)
            result[kind] = style
    for(var/kind in SpecialSwitches())
        if(istype(looks, /list) && looks[kind] && SwitchChoice(kind, looks) == looks[kind])
            result[kind] = looks[kind]
    return result

// BodyWindow.html mixes the same way.
/proc/LookColor(race, part, look)
    var/list/numbers = ReadLook(look)
    var/list/table = ToneTable(race, part)
    if(isnull(numbers[1]) || !table)
        return null
    var/tint = numbers[2] / 100 * (table.len - 1)
    var/row = min(round(tint), max(table.len - 2, 0))
    var/list/first = table[row + 1]
    var/list/second = table[min(row + 2, table.len)]
    return MixColors(ShadeColor(first, numbers[1]), ShadeColor(second, numbers[1]), tint - row)

/proc/ShadeColor(list/shades, number)
    var/shade = number / 100 * (shades.len - 1)
    var/column = min(round(shade), shades.len - 2)
    return MixColors(shades[column + 1], shades[column + 2], shade - column)

// ---- From a color to a recolored body

/proc/Brightness(color)
    var/red = text2num(copytext(color, 2, 4), 16)
    var/green = text2num(copytext(color, 4, 6), 16)
    var/blue = text2num(copytext(color, 6, 8), 16)
    return red * 0.299 + green * 0.587 + blue * 0.114

/proc/HasBodyState(state)
    var/static/list/states = icon_states('Bodies.dmi')
    return state in states

// The states that show a part of a body, one for each pattern.
/proc/PartStates(body, part)
    if(part == "skin")
        return list(body)
    var/list/found = list()
    while(HasBodyState("[body]_[part][found.len ? found.len + 1 : ""]"))
        found += "[body]_[part][found.len ? found.len + 1 : ""]"
        if(!IsOptionalPart(part))
            break
    return found

// The color a body is drawn in, its brightness, and that of its outline and of its
// highlights. Sorted by brightness, these are the pixels at 60%, 10% and 95%.
/proc/DrawnTone(state, file = 'Bodies.dmi')
    var/static/list/known = list()
    var/id = "[file] [state]"
    if(known[id])
        return known[id]
    // Of hair and eyes, the part on the head says enough and is measured much faster.
    var/is_small = findtext("[file]", "hair/") || findtext("[file]", "eyes/")
    var/rows = is_small ? 40 : 128
    var/list/counts = new(256)
    var/list/colors = new(256)
    var/total = 0
    var/is_soft = 0
    // The front is enough, unless there is nothing on it, like a tattoo on the back.
    for(var/direction in list(SOUTH, NORTH, EAST, WEST))
        var/icon/picture = icon(file, state, direction, 1, 0)
        var/icon/cover = file == 'Bodies.dmi' ? SkinCover(state, direction) : null
        for(var/x in 1 to picture.Width())
            for(var/y in max(picture.Height() - rows + 1, 1) to picture.Height())
                var/color = picture.GetPixel(x, y)
                if(!color || (cover && cover.GetPixel(x, y)))
                    continue
                var/level = min(round(Brightness(color), 1), 255) + 1
                counts[level]++
                colors[level] = copytext(color, 1, 8)
                // Half transparent ones are longer: #RRGGBBAA.
                if(length(color) > 7)
                    is_soft = 1
                total++
        if(total)
            break
    var/list/result = list("color" = "#808080", "base" = 128, "dark" = 64, "light" = 160)
    result["soft"] = is_soft
    var/seen = 0
    for(var/level in 1 to 256)
        if(!counts[level])
            continue
        if(seen <= total * 0.1)
            result["dark"] = level - 1
        if(seen <= total * 0.6)
            result["base"] = level - 1
            result["color"] = colors[level]
        if(seen <= total * 0.95)
            result["light"] = level - 1
        seen += counts[level]
    // A body in a single color has no outline to go by.
    result["dark"] = min(result["dark"], result["base"] - 10)
    // Hair can be mostly in the light or mostly in the shadow. What lies between both is its color.
    if(is_small)
        result["base"] = max(round((result["dark"] + result["light"]) / 2, 1), result["dark"] + 10)
    known[id] = result
    return result

// Turns brightness into the new color. The outline gets darker and stronger in
// color than the tone, the way it is drawn by hand. BodyWindow.html does the same.
/proc/ToneMatrix(state, color, file = 'Bodies.dmi')
    if(!color)
        return null
    var/list/drawn = DrawnTone(state, file)
    var/list/tone = list()
    for(var/position in list(2, 4, 6))
        tone += text2num(copytext(color, position, position + 2), 16)
    var/strongest = max(tone[1], tone[2], tone[3], 1)
    var/list/outline = list()
    for(var/channel in tone)
        outline += channel * (0.09 + 0.5 * channel / strongest)
    // As dark, compared to the tone, as the outline is drawn.
    var/outline_brightness = max(outline[1] * 0.299 + outline[2] * 0.587 + outline[3] * 0.114, 1)
    var/darker = drawn["dark"] / max(drawn["base"], 1) * Brightness(color) / outline_brightness
    var/list/slopes = list()
    for(var/i in 1 to 3)
        slopes += (tone[i] - outline[i] * darker) / (drawn["base"] - drawn["dark"])
    // A very pale body gets a little darker, so its highlights do not all end up white.
    var/overflow = 0
    for(var/i in 1 to 3)
        overflow = max(overflow, tone[i] + slopes[i] * (drawn["light"] - drawn["base"]) - 255)
    var/list/starts = list()
    for(var/i in 1 to 3)
        starts += (tone[i] - overflow * tone[i] / strongest - slopes[i] * drawn["base"]) / 255
    var/list/result = list()
    for(var/weight in list(0.299, 0.587, 0.114))
        for(var/slope in slopes)
            result += weight * slope
    return result + starts

// ---- On a character

/mob/player
    // Part = look, for every part that is not as drawn.
    var/list/looks = list()
    var/tmp/list/shown_parts

/mob/player/proc/SetLooks(list/new_looks)
    looks = CleanLooks(new_looks)
    ShowLooks()

/mob/player/proc/ShowLooks()
    icon = BodyIcon(icon_state, body_height, body_width)
    color = ToneMatrix(icon_state, LookColor(race, "skin", looks["skin"]))
    if(shown_parts)
        overlays -= shown_parts
    shown_parts = list()
    for(var/part in BodyParts())
        var/list/states = PartStates(icon_state, part)
        var/list/numbers = ReadLook(looks[part])
        var/pattern = IsOptionalPart(part) ? numbers[3] : 1
        if(pattern < 1 || pattern > states.len)
            continue
        var/image/picture = image(icon, states[pattern])
        picture.appearance_flags = RESET_COLOR
        picture.color = ToneMatrix(states[pattern], LookColor(race, part, looks[part]))
        shown_parts += picture
    overlays += shown_parts
    // The clothes come above the plates and the crest.
    ShowClothes(1)
    // Also renews the faded copies that other players see.
    ShowOffset()
