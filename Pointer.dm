// The mouse pointer over the map. Included by InterfaceSettings.dm.
//
// Pointer.dmi comes from Tools\DrawPointer.ps1 and has the states "" and "over".
// Its red, green and blue say how much of the pointer's color, its bright and
// its dark shade a pixel gets. Its click point is the tip. Pointer.js draws the
// same pointer in the windows. The color is part of the interface style.
//
// Give anything a player can use mouse_over_pointer = MOUSE_ACTIVE_POINTER, and
// the pointer lights up over it. This only looks different; it changes no rules.

/client
    // The color in use, so the picture is only made again when it changes.
    var/tmp/pointer_color

/client/proc/ApplyPointer()
    var/color = style["pointer"]
    if(color == pointer_color)
        return
    pointer_color = color
    var/icon/picture = icon('Pointer.dmi')
    picture.MapColors(color, MixColors(color, "#FFFFFF", 0.84), MixColors(color, "#000000", 0.84), "#000000")
    // While a gun is drawn, the reticle in CombatHud.dm takes its place.
    if(reticle_size >= 0)
        ShowReticle()
        // Unless the radial menu holds the aim, then both are seen.
        if(!is_aim_held)
            return
    mouse_pointer_icon = picture

// A browser never shows a pointer picture that sticks out of its page, however small
// it is. So the pages of the main window go on for 40 pixels behind the right and the
// bottom edge of their panel, where nobody sees them, and the pointer stays whole there.
// In Interface.dmf the browser controls are larger than their panels for this, and
// WidePage.html keeps the contents in the part that shows.
/client/proc/WidePage(page)
    return replacetext(page, "<head>", file2text('WidePage.html'))

// Until a page has loaded, its panel shows the Windows pointer. A map control shows
// ours at once. So an empty one, startcover in Interface.dmf, lies over the whole
// window until every page is ready.
#define START_COVER_LONGEST 80

/client/var/tmp/start_cover = 0

/client/proc/ShowStartCover()
    start_cover = 1
    winset(src, "startcover", list2params(list("background-color" = style["shell"], "is-visible" = "true")))
    // A page that never answers must not hide the game.
    spawn(START_COVER_LONGEST)
        HideStartCover()

/client/proc/CheckStartCover()
    if(chat_ready && panel_ready && line_ready && status_ready && (title_ready || !title_shown))
        HideStartCover()

/client/proc/HideStartCover()
    if(!start_cover)
        return
    start_cover = 0
    winset(src, "startcover", "is-visible=false")
