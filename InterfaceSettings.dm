#include "Pointer.dm"
#include "Divider.dm"
#include "WindowFrame.dm"
// Interface preferences: fonts, colour styles and their per-key save file.
// Bundled TrueType faces are available to Dream Seeker without installation.
var/global/list/interface_font_resources = list('fonts/Orbitron-Regular.ttf', 'fonts/Orbitron-Bold.ttf', 'fonts/Orbitron-Medium.ttf')

#define MAX_CUSTOM_STYLES 10
#define DEFAULT_STYLE "omni"

/client
    var/tmp/text_font_family = "Orbitron"
    var/tmp/chat_font_size = 14
    var/tmp/interface_settings_open = 0
    var/tmp/style_settings_open = 0

    // The colours on screen now. While editing, this holds the unsaved draft.
    var/tmp/list/style
    // The saved choice: a preset id, or "custom:" followed by a style name.
    var/tmp/style_id = DEFAULT_STYLE
    // Style name = list of colours.
    var/tmp/list/custom_styles

    var/tmp/is_editing_style = 0
    // Null while a new style is being created.
    var/tmp/edited_style_name
    var/tmp/draft_name = ""
    // Whether light and code move in the holographic windows.
    var/tmp/holo_moves = 1

// Preferences belong to the BYOND key, so rounds and reconnects keep them.
/client/New()
    var/ban_message = BanMessage(key)
    if(ban_message)
        // The cover would hide the message, see ShowStartCover() in Pointer.dm.
        winset(src, "startcover", "is-visible=false")
        src << "<b>[html_encode(ban_message)]</b>"
        // Returning null closes the connection.
        return null
    LoadInterfacePreferences()
    // As early as possible, so the Windows pointer shows as briefly as possible.
    ApplyPointer()
    . = ..()

/proc/StyleKeys()
    var/static/list/keys = list("shell", "panel", "chat_bg", "input_bg", "accent", "standard", "bold", "italic", "border", "scrollbar", "status_bg", "ooc", "pointer", "radial", "radial_select", "radial_active")
    return keys

/proc/InterfacePresets()
    var/static/list/presets = list(
        "omni" = list("title" = "Omni-Tool Orange", "colors" = list("shell" = "#211006", "panel" = "#321508", "chat_bg" = "#1D0D06", "input_bg" = "#49200C", "accent" = "#BD5915", "standard" = "#E8C39C", "bold" = "#FFF0D0", "italic" = "#F2B675", "border" = "#7A3A10", "scrollbar" = "#BD5915", "status_bg" = "#321508", "ooc" = "#7FC4E8", "pointer" = "#BD5915", "radial" = "#A34E16", "radial_select" = "#E07A28", "radial_active" = "#FFE9C9")),
        "blue" = list("title" = "Sci-Fi Blue", "colors" = list("shell" = "#06131F", "panel" = "#0B2236", "chat_bg" = "#051019", "input_bg" = "#12344F", "accent" = "#1B6FA3", "standard" = "#B4D5EA", "bold" = "#EAF7FF", "italic" = "#7CC4F0", "border" = "#1C4C6E", "scrollbar" = "#1B6FA3", "status_bg" = "#0B2236", "ooc" = "#F2B45C", "pointer" = "#1B6FA3", "radial" = "#1D6C9E", "radial_select" = "#3FA9E6", "radial_active" = "#DDF4FF")),
        "matrix" = list("title" = "Matrix Green", "colors" = list("shell" = "#040B06", "panel" = "#08190D", "chat_bg" = "#020703", "input_bg" = "#0D2B16", "accent" = "#187A32", "standard" = "#8FDE9E", "bold" = "#DBFFE1", "italic" = "#4FD06D", "border" = "#14522A", "scrollbar" = "#187A32", "status_bg" = "#08190D", "ooc" = "#E8D65A", "pointer" = "#187A32", "radial" = "#1B7A36", "radial_select" = "#37C463", "radial_active" = "#DDFFE4")))
    return presets

/client/proc/StyleColors(id)
    if(!istext(id))
        return null
    var/list/presets = InterfacePresets()
    var/list/preset = presets[id]
    if(preset)
        return preset["colors"]
    if(findtext(id, "custom:") == 1)
        return custom_styles[copytext(id, 8)]
    return null

// Show the saved choice again, falling back to orange if it no longer exists.
/client/proc/UseSavedStyle()
    var/list/colors = StyleColors(style_id)
    if(!colors)
        style_id = DEFAULT_STYLE
        colors = StyleColors(style_id)
    style = colors.Copy()

/client/proc/InterfacePreferencePath()
    // Guest keys change between connections and cannot own a save file.
    if(IsGuestAccount(key))
        return null
    return "data/players/[ckey]/interface.sav"

/client
    var/tmp/guest_notice_shown = 0

/client/proc/SaveInterfacePreferences()
    var/path = InterfacePreferencePath()
    if(!path)
        if(guest_notice_shown)
            return 0
        guest_notice_shown = 1
        src.ChatLine("You are connected as a guest, so interface settings last only until you disconnect. Log in to BYOND to keep them.")
        return 0
    var/savefile/file = new(path)
    file["version"] << 1
    file["font"] << text_font_family
    file["menu_size"] << menu_font_size
    file["chat_size"] << chat_font_size
    file["style"] << style_id
    file["custom_styles"] << custom_styles
    file["hide_titlebar"] << hide_titlebar
    file["hide_statusbar"] << hide_statusbar
    file["admin_on_join"] << admin_on_join
    file["use_wasd"] << use_wasd
    file["film_grain_level"] << film_grain
    file["holo_moves"] << holo_moves
    file["divider_side"] << divider_side
    file["divider_level"] << divider_level
    file["gear_open"] << gear_open
    file["radial_holds"] << radial_holds
    return 1

/client/proc/LoadInterfacePreferences()
    custom_styles = list()
    var/path = InterfacePreferencePath()
    if(path && fexists(path))
        var/savefile/file = new(path)
        var/font
        var/menu_size
        var/chat_size
        var/saved_style
        var/list/saved_custom
        file["font"] >> font
        file["menu_size"] >> menu_size
        file["chat_size"] >> chat_size
        file["style"] >> saved_style
        file["custom_styles"] >> saved_custom
        file["hide_titlebar"] >> hide_titlebar
        file["hide_statusbar"] >> hide_statusbar
        file["admin_on_join"] >> admin_on_join
        file["use_wasd"] >> use_wasd
        file["film_grain_level"] >> film_grain
        file["holo_moves"] >> holo_moves
        file["divider_side"] >> divider_side
        file["divider_level"] >> divider_level
        file["gear_open"] >> gear_open
        file["radial_holds"] >> radial_holds
        // Older files have no entry yet, which means the middle.
        if(!ValidDivider(divider_side))
            divider_side = 50
        if(!ValidDivider(divider_level))
            divider_level = 50
        // Older files have no entry yet, which means moving.
        holo_moves = isnull(holo_moves) || holo_moves ? 1 : 0
        // The same for the inventory, which means open.
        gear_open = isnull(gear_open) || gear_open ? 1 : 0
        // And for the radial menu, which means press.
        radial_holds = radial_holds ? 1 : 0
        hide_titlebar = hide_titlebar ? 1 : 0
        hide_statusbar = hide_statusbar ? 1 : 0
        // Older files have no entry yet, which means arrow keys.
        use_wasd = use_wasd ? 1 : 0
        if(!(film_grain in list(GRAIN_OFF, GRAIN_SUBTLE, GRAIN_MEDIUM, GRAIN_STRONG)))
            film_grain = GRAIN_SUBTLE
        // Check every value so a damaged file can never break the interface.
        if(font in list("Orbitron", "Arial"))
            text_font_family = font
        if(ValidInterfaceFontSize(menu_size))
            menu_font_size = menu_size
        if(ValidInterfaceFontSize(chat_size))
            chat_font_size = chat_size
        if(istype(saved_custom, /list))
            for(var/style_name in saved_custom)
                if(custom_styles.len >= MAX_CUSTOM_STYLES)
                    break
                // Styles saved before borders and scroll bars could be coloured.
                var/list/saved = istext(style_name) ? saved_custom[style_name] : null
                if(istype(saved, /list))
                    if(!saved["border"])
                        saved["border"] = saved["accent"]
                    if(!saved["scrollbar"])
                        saved["scrollbar"] = saved["accent"]
                    if(!saved["status_bg"])
                        saved["status_bg"] = saved["panel"]
                    if(!saved["ooc"])
                        saved["ooc"] = saved["italic"]
                    if(!saved["pointer"])
                        saved["pointer"] = saved["accent"]
                    if(!saved["radial"])
                        saved["radial"] = saved["accent"]
                    // Mixing needs real colors, and a damaged style is dropped below anyway.
                    if(!saved["radial_select"] && ValidTextColor(saved["accent"]))
                        saved["radial_select"] = MixColors(saved["accent"], "#FFFFFF", 0.3)
                    if(!saved["radial_active"])
                        saved["radial_active"] = saved["bold"]
                if(ValidStyleName(style_name) && ValidStyle(saved_custom[style_name]))
                    custom_styles[style_name] = saved_custom[style_name]
        if(istext(saved_style))
            style_id = saved_style
    UseSavedStyle()

/atom/proc/FormatChatAction(action_text)
    return "[NameMarkup()] [html_encode(action_text)]"

/client/proc/ApplyTextPreferences()
    var/native_size = menu_font_size * 0.75
    winset(src, "mainwindow", list("font-family" = text_font_family, "font-size" = native_size, "font-style" = ""))
    winset(src, "outputwindow.output", list("font-family" = text_font_family, "font-size" = chat_font_size * 0.75, "font-style" = ""))
    ApplyStyle()

/client/proc/ApplyStyle()
    // An open menu was drawn with the previous colours.
    CloseContextMenu()
    ApplyPointer()
    ColorStance()
    ColorRadial()
    var/shell = style["shell"]
    var/standard = style["standard"]
    for(var/control in list("mainwindow", "mapwindow", "outputwindow", "panelwindow", "gearwindow", "rpane", "linewindow", "statuswindow"))
        winset(src, control, list("background-color" = shell, "text-color" = standard))
    for(var/control in list("mainwindow.mainvsplit", "mainwindow.rightside", "mainwindow.leftside", "rpane.rpanewindow", "rpane.chatpane"))
        winset(src, control, list("background-color" = style["border"]))
    winset(src, "mapwindow.map", list("background-color" = shell))
    // The native chat is only seen until the chat page has loaded.
    var/chat_style = ChatStyles(text_font_family, chat_font_size * 0.75, standard, style["bold"], style["italic"])
    winset(src, "outputwindow.output", list("background-color" = style["chat_bg"], "text-color" = standard, "link-color" = style["italic"], "style" = chat_style))
    if(chat_ready)
        SendTheme("chatbrowser")
    if(panel_ready)
        SendTheme("panelbrowser")
    if(gear_ready)
        SendTheme("gearbrowser")
    if(line_ready)
        SendTheme("linebrowser")
    if(status_ready)
        SendTheme("statusbrowser")
    if(title_ready)
        SendTheme("titlebrowser")
    if(creator_loaded)
        SendTheme("character.browser")
    if(creator_body_loaded)
        SendTheme("character_body.browser")

/proc/ChatStyles(family, points, standard, bold, italic)
    var/medium = family == "Orbitron" ? "Orbitron Medium" : family
    return "body {font-family:[family];font-size:[points]pt;font-weight:normal;color:[standard];} b,strong {font-family:[family];font-weight:bold;color:[bold];} i,em {font-family:[medium];font-style:italic;color:[italic];}"

// Fill the placeholders that both settings pages share.
/client/proc/ThemedPage(page)
    src << browse_rsc('fonts/Orbitron-Regular.ttf', "Orbitron-Regular.ttf")
    src << browse_rsc('fonts/Orbitron-Medium.ttf', "Orbitron-Medium.ttf")
    src << browse_rsc('fonts/Orbitron-Bold.ttf', "Orbitron-Bold.ttf")
    page = replacetext(page, "__THEME_CSS__", file2text('Theme.css'))
    page = replacetext(page, "__THEME_JS__", file2text('Theme.js'))
    page = replacetext(page, "__POINTER_JS__", file2text('PointerPictures.js') + file2text('Pointer.js'))
    page = replacetext(page, "__DIVIDER_JS__", file2text('Divider.js'))
    page = replacetext(page, "__HOLO_CSS__", file2text('Holo.css'))
    page = replacetext(page, "__HOLO_JS__", file2text('Holo.js'))
    page = replacetext(page, "__HOLO_MOVES__", holo_moves ? "1" : "0")
    page = replacetext(page, "__CLIENT_REF__", "\ref[src]")
    page = replacetext(page, "__FONT__", text_font_family)
    page = replacetext(page, "__MENU_SIZE__", "[menu_font_size]")
    page = replacetext(page, "__CHAT_SIZE__", "[chat_font_size]")
    for(var/color_key in StyleKeys())
        page = replacetext(page, "__[uppertext(color_key)]__", style[color_key])
    return page

/client/proc/ShowInterfaceSettings()
    CloseContextMenu()
    var/page = ThemedPage(file2text('InterfaceSettings.html'))
    page = replacetext(page, "__ORBITRON_CHECKED__", text_font_family == "Orbitron" ? "checked" : "")
    page = replacetext(page, "__ARIAL_CHECKED__", text_font_family == "Arial" ? "checked" : "")
    interface_settings_open = 1
    var/window_width = max(780, menu_font_size * 28 + 236)
    var/window_height = max(560, menu_font_size * 30)
    OpenWindow(page, "interface_settings", "Text Settings", window_width, window_height, "interface_settings=close")

/client/Topic(href, list/href_list)
    // A link can name any client, so accept only the one that clicked it.
    if(href_list["window_ready"])
        if(usr && usr.client == src)
            WindowReady(href_list["window_ready"])
        return
    if(href_list["divider"])
        if(usr && usr.client == src)
            HandleDivider(href_list)
        return
    if(href_list["gear"])
        if(usr && usr.client == src)
            HandleGear(href_list)
        return
    if(href_list["search"])
        if(usr && usr.client == src)
            HandleSearch(href_list)
        return
    if(href_list["question"])
        if(usr && usr.client == src)
            ReadAnswer(href_list)
        return
    if(href_list["window_close"])
        if(usr && usr.client == src && (href_list["window_close"] in list("admin_players", "admin_log", "admin_mode")))
            CloseWindow(href_list["window_close"])
        return
    if(href_list["creator"])
        if(usr && usr.client == src)
            HandleCreator(href_list)
        return
    if(href_list["slot"])
        if(usr && usr.client == src)
            HandleSlot(href_list["slot"], text2num(href_list["number"]))
        return
    if(href_list["round_vote"])
        if(usr && usr.client == src)
            game_round.Vote(src, href_list["round_vote"])
        return
    if(href_list["mode_vote"])
        if(usr && usr.client == src)
            VoteMode(href_list["mode_vote"])
        return
    if(href_list["type_vote"])
        if(usr && usr.client == src)
            VoteType(href_list["type_vote"])
        return
    if(href_list["world_vote"])
        if(usr && usr.client == src)
            VoteWorld(text2num(href_list["world_vote"]))
        return
    if(href_list["end_vote"])
        if(usr && usr.client == src)
            game_round.EndVote(src, href_list["end_vote"])
        return
    if(href_list["server_mode"])
        if(usr && usr.client == src)
            HandleServerMode(href_list["server_mode"], text2num(href_list["slot"]))
        return
    if(href_list["admin_action"])
        if(usr && usr.client == src)
            HandleAdminAction(href_list["admin_action"], href_list["target"])
        return
    if(href_list["chat_action"])
        if(usr && usr.client == src)
            HandleChatAction(href_list["chat_action"], href_list["line"])
        return
    if(href_list["panel_verb"])
        if(usr && usr.client == src)
            RunPanelVerb(href_list["panel_verb"])
        return
    if(href_list["ui_style"])
        if(usr == mob && style_settings_open)
            HandleStyleAction(href_list)
        return
    if(href_list["interface_settings"])
        if(usr != mob || !interface_settings_open)
            return
        if(href_list["interface_settings"] == "close")
            interface_settings_open = 0
            src << browse(null, "window=interface_settings")
            return
        var/family = href_list["font"]
        var/menu_size = text2num(href_list["menu_size"])
        var/chat_size = text2num(href_list["chat_size"])
        if(!(family in list("Orbitron", "Arial")) || !ValidInterfaceFontSize(menu_size) || !ValidInterfaceFontSize(chat_size))
            src.ChatLine("Choose Orbitron or Arial and whole-number font sizes from 8 to 42.")
            return
        text_font_family = family
        menu_font_size = menu_size
        chat_font_size = chat_size
        ApplyTextPreferences()
        SaveInterfacePreferences()
        ShowInterfaceSettings()
        return
    return ..()

/proc/ValidInterfaceFontSize(size)
    return isnum(size) && size >= 8 && size <= 42 && size == round(size)

// These belong to the client, so they work in the lobby as well.
/client/verb/InterfaceSettings()
    set name = "Text Settings"
    set category = "Settings"
    ShowInterfaceSettings()

/client/verb/InterfaceStyle()
    set name = "Interface Style"
    set category = "Settings"
    ShowStyleSettings()

/client/proc/ShowStyleSettings()
    CloseContextMenu()
    style_settings_open = 1
    var/page = ThemedPage(file2text('WindowColors.html'))
    page = replacetext(page, "__MODE__", is_editing_style ? "editing" : "choosing")
    page = replacetext(page, "__STYLE_CARDS__", StyleCards())
    page = replacetext(page, "__GRAIN_BUTTONS__", GrainButtons())
    page = replacetext(page, "__TITLEBAR_SWITCH__", hide_titlebar ? "Hidden" : "Visible")
    page = replacetext(page, "__STATUSBAR_SWITCH__", hide_statusbar ? "Hidden" : "Visible")
    page = replacetext(page, "__HOLO_SWITCH__", holo_moves ? "On" : "Off")
    page = replacetext(page, "__EDITOR_TITLE__", edited_style_name ? "EDIT STYLE" : "CREATE STYLE")
    page = replacetext(page, "__STYLE_NAME__", html_encode(draft_name))
    OpenWindow(page, "window_colors", "Interface Style", 840, 880, "ui_style=close")

/client/proc/GrainButtons()
    var/list/labels = list("Off", "Subtle", "Medium", "Strong")
    var/buttons = ""
    for(var/i in 1 to labels.len)
        var/value = i - 1
        buttons += "<button type='button'[value == film_grain ? " class='main'" : ""] onclick=\"act('grain','[value]')\">[labels[i]]</button>"
    return buttons

/client/proc/StyleCards()
    var/list/cards = list("<h2>Presets</h2>")
    var/list/presets = InterfacePresets()
    for(var/id in presets)
        var/list/preset = presets[id]
        cards += StyleCard(id, preset["title"], preset["colors"], 0)
    cards += "<h2>My styles ([custom_styles.len]/[MAX_CUSTOM_STYLES])</h2>"
    if(!custom_styles.len)
        cards += "<p>Nothing saved yet.</p>"
    // Links carry a position, so names never have to be escaped inside a URL.
    for(var/i in 1 to custom_styles.len)
        var/style_name = custom_styles[i]
        cards += StyleCard("custom:[style_name]", style_name, custom_styles[style_name], i)
    return jointext(cards, "")

/client/proc/StyleCard(id, title, list/colors, position)
    var/is_active = id == style_id
    var/link_id = position ? "[position]" : id
    var/swatches = ""
    for(var/color_key in list("shell", "input_bg", "accent", "italic", "bold"))
        swatches += "<i style='background:[colors[color_key]]'></i>"
    var/card = "<div class='card[is_active ? " active" : ""]'><span class='swatches'>[swatches]</span><span class='title'>[html_encode(title)]</span>"
    if(is_active)
        card += "<span class='state'>Active</span>"
    else
        card += "<button type='button' onclick=\"act('pick','[link_id]')\">Use</button>"
    if(position)
        card += "<button type='button' onclick=\"act('edit','[link_id]')\">Edit</button>"
        card += "<button type='button' onclick=\"askDelete(this,'[link_id]')\">Delete</button>"
    return card + "</div>"

/proc/ValidTextColor(value)
    var/static/regex/hex = regex(@"^#[a-fA-F0-9]{6}$")
    return istext(value) && length(value) == 7 && hex.Find(value)

/proc/ValidStyle(list/colors)
    if(!istype(colors, /list))
        return 0
    for(var/color_key in StyleKeys())
        if(!ValidTextColor(colors[color_key]))
            return 0
    return 1

/proc/ValidStyleName(value)
    var/static/regex/allowed = regex(@"^[A-Za-z0-9][A-Za-z0-9 _-]{0,23}$")
    return istext(value) && allowed.Find(value)

/client/proc/CustomStyleAt(position)
    var/index = text2num(position)
    if(!isnum(index) || index != round(index) || index < 1 || index > custom_styles.len)
        return null
    return custom_styles[index]

/client/proc/StopEditingStyle()
    is_editing_style = 0
    edited_style_name = null
    draft_name = ""

/client/proc/HandleStyleAction(list/fields)
    var/id = fields["id"]
    switch(fields["ui_style"])
        if("pick")
            var/list/presets = InterfacePresets()
            if(!(id in presets))
                var/chosen = CustomStyleAt(id)
                if(!chosen)
                    return
                id = "custom:[chosen]"
            StopEditingStyle()
            style_id = id
            UseSavedStyle()
            SaveInterfacePreferences()
        if("grain")
            var/value = text2num(id)
            if(!(value in list(GRAIN_OFF, GRAIN_SUBTLE, GRAIN_MEDIUM, GRAIN_STRONG)))
                return
            film_grain = value
            ApplyFilmGrain()
            SaveInterfacePreferences()
        if("holo")
            holo_moves = !holo_moves
            SaveInterfacePreferences()
        if("titlebar")
            hide_titlebar = !hide_titlebar
            ApplyWindowFrame()
            SaveInterfacePreferences()
        if("statusbar")
            hide_statusbar = !hide_statusbar
            ApplyWindowFrame()
            SaveInterfacePreferences()
        if("create")
            if(custom_styles.len >= MAX_CUSTOM_STYLES)
                src.ChatLine("You can save up to [MAX_CUSTOM_STYLES] styles. Delete one first.")
                return
            // A new style always starts from the default orange.
            StopEditingStyle()
            is_editing_style = 1
            var/list/base = StyleColors(DEFAULT_STYLE)
            style = base.Copy()
        if("edit")
            var/chosen = CustomStyleAt(id)
            if(!chosen)
                return
            is_editing_style = 1
            edited_style_name = chosen
            draft_name = chosen
            var/list/base = custom_styles[chosen]
            style = base.Copy()
        if("delete")
            var/chosen = CustomStyleAt(id)
            if(!chosen)
                return
            custom_styles -= chosen
            StopEditingStyle()
            UseSavedStyle()
            SaveInterfacePreferences()
        if("preview")
            if(!is_editing_style || !ReadDraft(fields))
                return
        if("save")
            if(!is_editing_style || !ReadDraft(fields) || !SaveDraft())
                return
        if("cancel")
            StopEditingStyle()
            UseSavedStyle()
        if("close")
            StopEditingStyle()
            UseSavedStyle()
            ApplyStyle()
            style_settings_open = 0
            src << browse(null, "window=window_colors")
            return
        else
            return
    ApplyStyle()
    ShowStyleSettings()
    if(interface_settings_open)
        ShowInterfaceSettings()

/client/proc/ReadDraft(list/fields)
    if(!ValidStyle(fields))
        src.ChatLine("Choose a valid color for every part of the style.")
        return 0
    for(var/color_key in StyleKeys())
        style[color_key] = fields[color_key]
    draft_name = copytext(trimtext("[fields["style_name"]]"), 1, 25)
    return 1

/client/proc/SaveDraft()
    if(!ValidStyleName(draft_name))
        src.ChatLine("Name your style with 1-24 letters (A-Z), numbers, spaces, underscores or hyphens.")
        return 0
    if(!edited_style_name && custom_styles.len >= MAX_CUSTOM_STYLES)
        return 0
    for(var/other in custom_styles)
        if(other != edited_style_name && lowertext(other) == lowertext(draft_name))
            src.ChatLine("You already have a style with that name.")
            return 0
    if(edited_style_name && edited_style_name != draft_name)
        custom_styles -= edited_style_name
    custom_styles[draft_name] = style.Copy()
    style_id = "custom:[draft_name]"
    var/saved_name = draft_name
    StopEditingStyle()
    if(SaveInterfacePreferences())
        src.ChatLine("Style <b>[html_encode(saved_name)]</b> saved.")
    return 1

// Mix two "#RRGGBB" colours; amount 0 returns the first, 1 the second.
/proc/MixColors(first, second, amount)
    var/list/channels = list()
    for(var/position in list(2, 4, 6))
        var/from = text2num(copytext(first, position, position + 2), 16)
        var/target = text2num(copytext(second, position, position + 2), 16)
        channels += round(from + (target - from) * amount, 1)
    return rgb(channels[1], channels[2], channels[3])
