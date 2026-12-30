#include "Doors.dm"
#include "Combat.dm"

/obj/spawnpoint
    name = "Player Spawn"
    icon = 'Spawn.dmi'
    icon_state = "spawn"
    density = 0
    invisibility = 101
// A non-interactive world overlay, above players but below the darkness.
/obj/effect/point_glow
    name = "pointing glow"
    density = 0
    mouse_opacity = 0
    plane = EFFECTS_PLANE
    layer = 100
    alpha = 0
    var/pulse_half_time = 4
    var/pulse_count = 5

/obj/effect/point_glow/New()
    ..()
    // Draw the tile indicator natively; no additional sprite asset is needed.
    var/static/icon/glow_icon
    if(!glow_icon)
        glow_icon = icon('Floor.dmi', "testfloor")
        glow_icon.Scale(world.icon_size, world.icon_size)
        glow_icon.DrawBox("#FFD86B", 1, 1, world.icon_size, world.icon_size)
        glow_icon.DrawBox(null, 4, 4, world.icon_size - 3, world.icon_size - 3)
    icon = glow_icon
    filters += filter(type = "drop_shadow", x = 0, y = 0, size = 4, color = "#FFBF40")

    // Five complete fade-in/fade-out pulses, then remove the indicator.
    animate(src, alpha = 255, time = pulse_half_time, loop = pulse_count)
    animate(alpha = 0, time = pulse_half_time)
    spawn(Duration())
        del(src)

/obj/effect/point_glow/proc/Duration()
    return pulse_half_time * 2 * pulse_count
// Omni-tool-inspired menu rows with a shared rounded frame in the owner's style.
/obj/context_menu
    plane = 101
    layer = 2
    mouse_opacity = 2
    mouse_over_pointer = MOUSE_ACTIVE_POINTER
    // Screen hit testing uses the icon, not physical collision bounds.
    var/client/menu_owner
    var/is_highlighted = 0
    // "top", "middle" or "bottom": only the outer corners are rounded.
    var/row_place = "middle"
    var/row_width = 120
    var/row_height = 24
    var/menu_font_pixels = 14
    var/menu_font_family = "Orbitron"
    var/text_padding = 6
    var/frame_radius = 4

/obj/context_menu/proc/Configure(font_size, zoom = 1, measured_width = 0, measured_height = 0, letters = 9)
    // Cancel map zoom so the preference describes visible screen pixels.
    zoom = max(0.01, zoom)
    menu_font_pixels = max(1, round(font_size / zoom))
    row_height = max(4, round((font_size + 8) / zoom))
    // Room for the longest label in bold, plus the marks on the right. Orbitron
    // is a wide font, at up to about one font size per letter.
    row_width = max(12, round((font_size * letters * 0.95 + 28) / zoom))
    text_padding = max(1, round(6 / zoom))
    frame_radius = max(1, min(round(4 / zoom), round(row_height / 3)))
    // Use the client's text metrics when available; never clip the line box.
    row_width = max(row_width, measured_width + text_padding * 2 + round(12 / zoom))
    row_height = max(row_height, measured_height + 2)
    maptext_width = row_width - text_padding * 2
    maptext_height = row_height
    maptext_x = text_padding
    maptext_y = 0
    UpdateStyle()

/obj/context_menu/proc/UpdateStyle()
    var/static/list/backgrounds = list()
    var/list/colors = menu_owner ? menu_owner.style : null
    if(!colors)
        var/list/presets = InterfacePresets()
        var/list/preset = presets["omni"]
        colors = preset["colors"]
    var/panel = colors["panel"]
    var/accent = colors["accent"]
    var/is_top_row = row_place == "top"
    var/is_bottom_row = row_place == "bottom"
    var/cache_key = "omni:[row_width]x[row_height]:[frame_radius]:[row_place]:[is_highlighted]:[panel]:[accent]"
    if(!backgrounds[cache_key])
        var/icon/background = icon('Floor.dmi', "testfloor")
        background.Scale(row_width, row_height)
        background.DrawBox(null, 1, 1, row_width, row_height)
        var/border_color = is_highlighted ? MixColors(accent, "#FFFFFF", 0.4) : accent
        // Scanline drawing gives the outer frame rounded corner cutouts.
        // Only the upper/lower outer corners round off, joining both rows.
        for(var/y in 1 to row_height)
            var/inset = 0
            var/distance = 0
            if(is_top_row && y > row_height - frame_radius)
                distance = y - (row_height - frame_radius)
            else if(is_bottom_row && y <= frame_radius)
                distance = frame_radius + 1 - y
            if(distance)
                inset = round(frame_radius - sqrt(max(0, frame_radius * frame_radius - distance * distance)))
            background.DrawBox(border_color, inset + 1, y, row_width - inset, y)
            var/is_outer_edge = (is_top_row && y == row_height) || (is_bottom_row && y == 1)
            if(!is_outer_edge && row_width - inset * 2 > 4)
                var/gradient = y / row_height
                var/fill_color
                if(is_highlighted)
                    fill_color = MixColors(accent, "#000000", 0.25 * (1 - gradient))
                else
                    fill_color = MixColors(panel, accent, 0.25 * gradient)
                background.DrawBox(fill_color, inset + 2, y, row_width - inset - 1, y)
        // Fine amber technical marks on the right, clear of the text.
        if(row_width > 28 && row_height > 8)
            var/accent_color = is_highlighted ? MixColors(accent, "#FFFFFF", 0.6) : accent
            background.DrawBox(accent_color, row_width - 8, 4, row_width - 4, 4)
            background.DrawBox(accent_color, row_width - 5, 6, row_width - 4, 6)
        backgrounds[cache_key] = background
    icon = backgrounds[cache_key]
    var/text_color = is_highlighted ? colors["bold"] : colors["standard"]
    maptext = LabelMarkup(name, text_color, is_highlighted)
/obj/context_menu/proc/LabelMarkup(label, text_color = "#E8C39C", selected = 0)
    // Set font and line height on the block itself, not just an inline span.
    // No "white-space:nowrap" here: labels with a space then lose their first word.
    var/font_weight = selected ? "bold" : "normal"
    return "<div style='font-family:[menu_font_family];font-weight:[font_weight];font-size:[menu_font_pixels]px;line-height:1;color:[text_color];margin:0'>[html_encode(label)]</div>"
/obj/context_menu/MouseEntered(location, control, params)
    if(is_highlighted || !menu_owner || !menu_owner.context_entries)
        return
    menu_owner.SetContextHover(1)
    is_highlighted = 1
    UpdateStyle()

/obj/context_menu/MouseExited(location, control, params)
    if(!is_highlighted || !menu_owner || !menu_owner.context_entries)
        return
    menu_owner.SetContextHover(0)
    is_highlighted = 0
    UpdateStyle()
/obj/context_menu/Click(location, control, params)
    var/list/click = params2list(params)
    if(!menu_owner || !click["left"])
        return
    menu_owner.RunContextAction(name)

// All entities can override their native description individually.
/atom
    desc = "You take a closer look."

// What the right-click menu offers besides "Look at" and "Search", for example list("Open").
/atom/proc/ContextActions(mob/player/user)
    return list()

/atom/proc/DoContextAction(action, mob/player/user)
    return

