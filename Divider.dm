// The dividers between the map, the panel and the chat. Included by InterfaceSettings.dm.
//
// BYOND's own splitter keeps showing the Windows pointer, so there is none in
// Interface.dmf. Map and right side are two controls beside each other, panel
// and chat two controls above each other. Divider.js notices the dragging and
// reports it here, and MoveDivider() gives both controls their new place.
//
// The panel with the inventory (leftside) has a fixed width beside the map. Its room
// comes from the right side first, so the map keeps its size while that is possible.

#define DIVIDER_LEAST 12
#define DIVIDER_MOST 88

/client
    // How much of the space the map (side) and the panel (level) get, in percent.
    // For the map, that is without the inventory beside it.
    var/tmp/divider_side = 50
    var/tmp/divider_level = 50
    // The space that both controls share, measured when the dragging begins.
    var/tmp/divider_width = 0
    var/tmp/divider_height = 0
    var/tmp/divider_measuring = 0
    // Where the line right of the map is now, in percent of the whole window.
    var/tmp/divider_edge = 50
    // Where the mouse has just moved it, or null.
    var/tmp/divider_wanted
    // Pixels of the inventory: in use now, and from the next change on.
    var/tmp/gear_width = 0
    var/tmp/gear_next_width = 0

/proc/ValidDivider(part)
    return isnum(part) && part >= DIVIDER_LEAST && part <= DIVIDER_MOST

/client/proc/HandleDivider(list/fields)
    var/part = text2num(fields["part"])
    var/which = fields["divider"]
    if(!ValidDivider(part) || !(which in list("side", "level")))
        return
    if(which == "side")
        divider_wanted = part
    else
        divider_level = part
    if(fields["begins"])
        divider_width = 0
    MoveDivider(which)
    if(fields["ends"])
        SaveInterfacePreferences()
        TellDividers()

// Both pages have a strip, so each has to know where the dividers are. The character
// slots on the title screen are as high as the panel beside them.
/client/proc/TellDividers()
    var/list/pages = list("panelbrowser", "chatbrowser")
    if(title_ready)
        pages += "titlebrowser"
    for(var/page in pages)
        src << output(list2params(list("[divider_edge]", "[divider_level]")), "[page]:setDividers")

/client/proc/MoveDivider(which)
    var/is_side = which == "side"
    var/first = is_side ? "mainwindow.mainvsplit" : "rpane.rpanewindow"
    var/second = is_side ? "mainwindow.rightside" : "rpane.chatpane"
    if(!divider_width)
        // The answer takes a moment, and the next movement can arrive before it.
        // It must not measure too, while the panels are being moved. Its new
        // place is not lost, because it is read below.
        if(divider_measuring)
            return
        divider_measuring = 1
        // Both in one question, so the two sizes belong together.
        var/list/sizes = params2list(winget(src, "[first];[second]", "size"))
        divider_measuring = 0
        var/list/first_size = splittext("[sizes["[first].size"]]", "x")
        var/list/second_size = splittext("[sizes["[second].size"]]", "x")
        if(first_size.len != 2 || second_size.len != 2)
            return
        divider_width = text2num(first_size[1])
        divider_height = text2num(first_size[2])
        if(is_side)
            divider_width += text2num(second_size[1]) + gear_width
        else
            divider_height += text2num(second_size[2])
    // Read again: the mouse may have moved on while the sizes were on their way.
    var/w = divider_width
    var/h = divider_height
    if(is_side)
        gear_width = gear_next_width
        if(!isnull(divider_wanted))
            divider_side = max(DIVIDER_LEAST, min(divider_wanted - gear_width / w * 100, DIVIDER_MOST))
            divider_wanted = null
        var/right = max(w - gear_width - round(w * divider_side / 100, 1), round(w * (100 - DIVIDER_MOST) / 100, 1))
        var/x = w - right
        divider_edge = round(x / w * 100, 0.1)
        winset(src, null, "[first].pos=[gear_width],0;[first].size=[x - gear_width]x[h];[first].anchor2=[divider_edge],100;[second].pos=[x],0;[second].size=[right]x[h];[second].anchor1=[divider_edge],0")
        if(gear_width)
            winset(src, null, "mainwindow.leftside.pos=0,0;mainwindow.leftside.size=[gear_width]x[h];mainwindow.leftside.is-visible=true")
        else
            winset(src, "mainwindow.leftside", "is-visible=false")
    else
        var/part = divider_level
        var/y = round(h * part / 100, 1)
        winset(src, null, "[first].size=[w]x[y];[first].anchor2=100,[part];[second].pos=0,[y];[second].size=[w]x[h - y];[second].anchor1=0,[part]")

// The places from last time, once the windows exist.
/client/proc/RestoreDividers()
    for(var/which in list("side", "level"))
        divider_width = 0
        MoveDivider(which)

// Gives the inventory its room, or takes it away on the title screen.
/client/proc/PlaceGearPanel()
    gear_next_width = title_shown || !istype(mob, /mob/player) ? 0 : gear_open ? gear_wide : gear_slim
    spawn(0)
        // Another change is still waiting for its answer.
        for(var/i in 1 to 20)
            if(!divider_measuring)
                break
            sleep(1)
        if(gear_width == gear_next_width)
            return
        divider_width = 0
        MoveDivider("side")
        TellDividers()
