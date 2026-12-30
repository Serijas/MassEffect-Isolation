#include "Bodies.dm"
/mob/player
    name = "Player"
    // Bodies.dm picks the state that fits the race and sex.
    icon = 'Bodies.dmi'
    icon_state = "human_male"
    density = 1
    mouse_over_pointer = MOUSE_ACTIVE_POINTER
    bound_width = 64
    bound_height = 64

    var/walk_delay = 4
    var/run_delay = 2
    var/is_running = 0
    var/next_move_time = 0
    var/tmp/next_point_time = 0
    var/tmp/is_disconnected = 0

    animate_movement = SLIDE_STEPS


/mob/player/Login()
    ..()
    client.LoadWindows()
    client.HideTitleScreen()
    client.ApplyTextPreferences()
    client.ApplyWindowFrame()
    // The client is new after a reconnect, so set its rights here every time.
    client.SetupAdmin()
    ApplyServerMode()
    client.ApplyMovementControls()
    client.StartVision()
    client.ShowVignette()
    client.ApplyFilmGrain()
    client.StartCombatView()
    SightChanged()
    if(is_disconnected)
        is_disconnected = 0
        src.ChatLine("Welcome back, [NameMarkup()]. You are in control of your character again.")
    else
        src.ChatLine("Welcome to the development world, [NameMarkup()]. Press Enter to speak and Escape to cancel.")


/mob/player/Move(NewLoc, Dir)
    if(IsLying())
        return 0
    // Native directional commands must also turn in place while Ctrl is held.
    if(client && client.is_turning)
        if(Dir)
            dir = Dir
            SightChanged()
        return 0

    if(cover_dir && !is_cover_moving)
        return CoverMove(Dir)

    if(world.time < next_move_time)
        return 0

    // A map menu must not remain active while the view is moving.
    if(client && client.context_entries)
        client.CloseContextMenu()

    var/step_delay = (is_running && CanRun() ? run_delay : walk_delay) * SlowFactor() * LegFactor()

    glide_size = (64 * world.tick_lag) / step_delay

    if(client)
        client.glide_size = glide_size

    // Whoever aims at someone keeps facing them, see Facing.dm.
    FindAimTarget()
    var/faced = dir
    var/turf/start = loc

    . = ..()

    // Where the feet go, also if the character looks somewhere else.
    var/walked = (dir & (dir - 1)) ? dir & (EAST | WEST) : dir
    // Walking into a wall still turns the character.
    dir = AimFacing(faced) || walked
    if(.)
        NoteGlide(start, step_delay)
        DragBlood(start)
    SightChanged()

    if(.)
        next_move_time = world.time + step_delay
        // A real step always starts from the middle of the tile.
        ResetShuffle()
        // Walking up to a door already wakes it. Passing by does not.
        var/obj/door/door = DoorOn(get_step(src, walked))
        if(door)
            door.Approach(src)
        MayTrip()

// So does walking against it.
/mob/player/Bump(atom/obstacle)
    ..()
    if(istype(obstacle, /obj/door) || istype(obstacle, /obj/effect/door_part))
        var/obj/door/door = DoorOn(obstacle.loc)
        if(door)
            door.Approach(src)

// Space, see Interface.dmf.
/mob/player/verb/StartRun()
    set name = ".start-run"
    is_running = 1

/mob/player/verb/StopRun()
    set name = ".stop-run"
    is_running = 0
// Facing changes do not consume movement time or alter collision bounds.
/mob/player/verb/FaceDirection(direction as num)
    set name = ".face-direction"
    set hidden = 1
    if(!IsLying() && (direction in list(NORTH, SOUTH, EAST, WEST, NORTHEAST, NORTHWEST, SOUTHEAST, SOUTHWEST)))
        dir = direction
        SightChanged()

// Shuffling moves the character's picture within its own tile, for example to
// lean against a wall. The character still stands on the same tile for the game.
// Ctrl plus the four keys that do not walk: arrows in WASD mode and vice versa.
// Holding Shift as well moves in bigger steps, up to the same limits.
#define SHUFFLE_SIDEWAYS 14
#define SHUFFLE_UP 40
#define SHUFFLE_DOWN 2
#define SHUFFLE_FAST_STEP 3
// Tenths of a second per step. Slightly below two ticks, to allow for rounding.
#define SHUFFLE_DELAY 0.7

/mob/player
    var/tmp/shuffle_x = 0
    var/tmp/shuffle_y = 0
    var/tmp/next_shuffle_x = 0
    var/tmp/next_shuffle_y = 0

/mob/player/verb/Shuffle(direction as num, is_fast as num)
    set name = ".shuffle"
    set hidden = 1
    // Do not queue up behind other commands, or it would go on after release.
    set instant = 1
    var/pixels = is_fast ? SHUFFLE_FAST_STEP : 1
    var/new_x = shuffle_x
    var/new_y = shuffle_y
    // Each axis has its own pace, so two keys together move diagonally.
    if((direction & (EAST | WEST)) && world.time >= next_shuffle_x)
        next_shuffle_x = world.time + SHUFFLE_DELAY
        new_x += (direction & EAST) ? pixels : -pixels
    if((direction & (NORTH | SOUTH)) && world.time >= next_shuffle_y)
        next_shuffle_y = world.time + SHUFFLE_DELAY
        new_y += (direction & NORTH) ? pixels : -pixels
    SetShuffle(max(-SHUFFLE_SIDEWAYS, min(new_x, SHUFFLE_SIDEWAYS)), max(-SHUFFLE_DOWN, min(new_y, SHUFFLE_UP)))

/mob/player/proc/ResetShuffle()
    SetShuffle(0, 0)

/mob/player/proc/SetShuffle(new_x, new_y)
    if(new_x == shuffle_x && new_y == shuffle_y)
        return
    shuffle_x = new_x
    shuffle_y = new_y
    ShowOffset()

/mob/player/verb/SwitchMovementControls()
    set name = "WASD/Arrows"
    set category = "Settings"
    if(!client)
        return
    client.use_wasd = !client.use_wasd
    client.ApplyMovementControls()
    client.SaveInterfacePreferences()
    src.ChatLine((client.use_wasd ? "WASD controls enabled." : "Arrow key controls enabled."))

/client
    show_popup_menus = 0
    var/tmp/use_wasd = 0
    var/tmp/is_typing = 0
    var/tmp/is_turning = 0

/client/proc/ApplyMovementControls()
    is_turning = 0
    winset(src, "mainwindow", list("macro" = use_wasd ? "wasd" : "macro"))
    CloseChatLine()

// The chat line is a web page (ChatLine.html), because the native input control
// reads everything as commands and interferes with ordinary sentences.
/client/proc/OpenChatLine(prefix = "")
    if(!istype(mob, /mob/player) || !line_ready)
        return
    StartTyping()
    winset(src, "linebrowser", "focus=true")
    src << output(list2params(list(prefix)), "linebrowser:openLine")

// Key releases do not reach the game while the chat line has the keyboard.
/client/proc/StartTyping()
    is_typing = 1
    is_turning = 0
    CloseContextMenu()
    if(istype(mob, /mob/player))
        var/mob/player/player = mob
        player.is_running = 0

/client/proc/CloseChatLine()
    is_typing = 0
    winset(src, "mapwindow.map", "focus=true")

/client/verb/BeginChat()
    set name = ".begin-chat"
    set hidden = 1
    OpenChatLine()

/client/proc/HandleChatAction(action, line)
    if(action == "open")
        StartTyping()
        return
    CloseChatLine()
    if(action == "send")
        SubmitChat(line)

// Plain text is spoken. A leading "/" runs a command, such as /emote waves.
/client/proc/SubmitChat(line)
    line = trimtext("[line]")
    if(!length(line) || !istype(mob, /mob/player))
        return
    if(copytext(line, 1, 2) == "/")
        line = trimtext(copytext(line, 2))
        if(findtext(line, "me ") == 1)
            line = "emote " + copytext(line, 4)
        if(IsQuickEmote(line))
            var/mob/player/actor = mob
            actor.Emote(line)
            return
        // A chat mode without any text does nothing.
        if(!(lowertext(line) in list("", "me", "say", "whisper", "shout", "emote", "looc", "ooc")))
            winset(src, null, list("command" = line))
        return
    var/mob/player/player = mob
    // "ooc Hello" and "looc: Hello" never become speech, even without a slash.
    var/static/regex/out_of_character = regex(@"^(l?ooc)(\s*:|\s|$)", "i")
    if(out_of_character.Find(line))
        var/is_local = lowertext(out_of_character.group[1]) == "looc"
        player.SendOutOfCharacter(copytext(line, length(out_of_character.match) + 1), is_local)
        return
    // Accept the old way of typing: say "Hello
    if(findtext(line, "say \"") == 1)
        line = copytext(line, 5)
    player.Say(line)

// Clicking the map or a panel hands the keyboard back to the game.
/client/verb/FocusGame()
    set name = ".focus-game"
    set hidden = 1
    CloseChatLine()

/client/verb/BeginTurning()
    set name = ".begin-turning"
    set hidden = 1
    if(!istype(mob, /mob/player))
        return
    // Only the map receives this key, so the player is not typing any more.
    is_typing = 0
    is_turning = 1
    winset(src, "mapwindow.map", "focus=true")

/client/verb/EndTurning()
    set name = ".end-turning"
    set hidden = 1
    is_turning = 0
// Ctrl + single-click turns immediately, including while pointing is on cooldown.
/client/Click(atom/target, location, control, params)
    // Before typing ends, because that changes the pointer.
    target = ThingAtAim(target)
    if(is_typing)
        CloseChatLine()
    var/list/click = params2list(params)
    if(istype(target, /obj/context_menu) || istype(target, /obj/effect/hud/radial))
        return ..()
    if(istype(mob, /mob/player))
        var/mob/player/person = mob
        if(person.IsLying())
            return
        // In cover the right button peeks, see Weapons.dm. The menu opens there while the radial
        // menu is open.
        if(click["right"] && person.cover_dir && !is_aim_held)
            return
    target = SeenTarget(target, params)
    if(click["right"] && istype(mob, /mob/player) && target)
        OpenContextMenu(target, params)
        return
    if(click["left"])
        CloseContextMenu()
    if(!istype(mob, /mob/player) || !target || !click["ctrl"] || !click["left"] || click["right"] || click["middle"])
        return ..()

    var/turf/tile = TargetTurf(target)
    if(!tile)
        return ..()
    var/facing = CardinalToward(mob, tile)
    if(facing)
        mob.dir = facing
        var/mob/player/turning = mob
        turning.SightChanged()

// The native double-click event adds pointing to the initial click's turn.
/client/DblClick(atom/target, location, control, params)
    var/list/click = params2list(params)
    target = SeenTarget(ThingAtAim(target), params)
    if(!istype(mob, /mob/player) || !target || !click["ctrl"] || !click["left"] || click["right"] || click["middle"])
        return ..()

    var/mob/player/player = mob
    if(player.IsLying())
        return
    var/turf/tile = TargetTurf(target)
    if(!tile)
        return ..()
    var/facing = CardinalToward(mob, tile)
    if(facing)
        mob.dir = facing
        player.SightChanged()

    if(world.time < player.next_point_time || player.is_ghosting || player.IsDown())
        return
    var/obj/effect/point_glow/glow = new(tile)
    // It deletes itself when it ends, so this has to be over before.
    if(tile == player.loc)
        player.ShowsOnBody(glow, glow.Duration() - 1)
    // Share the animation's duration so the cooldown always ends with it.
    player.next_point_time = world.time + glow.Duration()

    // Use name strings directly: atom interpolation can add articles.
    player.ShowToWatchers("[player.NameMarkup()] points at [ismob(target) ? target.NameMarkup() : html_encode(target.name)].")

// Clicking something hidden behind your back only finds the floor it is on.
/client/proc/SeenTarget(atom/target, params)
    if(!istype(target, /atom/movable) || !istype(mob, /mob/player))
        return target
    if(target == mob)
        // Your body is two tiles tall. A click further away landed on something
        // attached to it, such as the darkness, and really means that tile.
        var/turf/clicked = IsReticleApart() ? null : TileUnderMouse(params)
        if(clicked && clicked != mob.loc && clicked != get_step(mob, NORTH))
            return clicked
        return target
    var/mob/player/viewer = mob
    var/turf/tile = TurfOf(target)
    if(!tile || viewer.SightLevel(target) != SIGHT_NONE)
        return target
    return tile

/client/proc/TargetTurf(atom/target)
    while(target && !isturf(target))
        target = target.loc
    return target
/client
    var/tmp/atom/context_target
    var/tmp/list/context_entries
    var/tmp/menu_font_size = 14
    var/tmp/context_hover = 0
    var/tmp/context_timer_token = 0

/client/proc/CloseContextMenu()
    context_timer_token++
    context_hover = 0
    context_target = null
    if(context_entries)
        for(var/obj/context_menu/entry in context_entries)
            screen -= entry
            del(entry)
        context_entries = null

/client/proc/OpenContextMenu(atom/target, params)
    CloseContextMenu()
    var/open_token = context_timer_token
    var/list/click = params2list(params)
    var/position = click["screen-loc"]
    if(!position || !TargetTurf(target))
        return
    var/view_width
    var/view_height
    if(isnum(view))
        view_width = view * 2 + 1
        view_height = view_width
    else
        var/list/view_parts = splittext("[view]", "x")
        view_width = text2num(view_parts[1])
        view_height = view_parts.len > 1 ? text2num(view_parts[2]) : view_width
    var/list/map_pixels = splittext(winget(src, "mapwindow.map", "view-size"), "x")
    if(open_token != context_timer_token || !target)
        return
    var/zoom = 1
    if(map_pixels.len == 2 && text2num(map_pixels[1]) > 0)
        zoom = text2num(map_pixels[1]) / (view_width * world.icon_size)
    var/list/choices = list("Look at", "Search") + target.ContextActions(mob) + "Nevermind"
    var/longest = ""
    for(var/choice in choices)
        if(length(choice) > length(longest))
            longest = choice
    var/obj/context_menu/first_row = new
    first_row.row_place = "top"
    first_row.menu_owner = src
    first_row.name = "Look at"
    first_row.menu_font_family = text_font_family
    first_row.Configure(menu_font_size, zoom)
    // Measure the longest label using Dream Seeker's actual text renderer.
    var/list/text_metrics = splittext(MeasureText(first_row.LabelMarkup(longest, style["standard"], 1), "", 0), "x")
    if(open_token != context_timer_token || !target)
        del(first_row)
        return
    var/text_width = text_metrics.len == 2 ? text2num(text_metrics[1]) : 0
    var/text_height = text_metrics.len == 2 ? text2num(text_metrics[2]) : 0
    first_row.Configure(menu_font_size, zoom, text_width, text_height, length(longest))
    var/row_height = first_row.row_height
    var/menu_width = first_row.row_width
    var/list/axes = splittext(position, ",")
    if(axes.len != 2)
        del(first_row)
        return
    var/list/x_parts = splittext(axes[1], ":")
    var/list/y_parts = splittext(axes[2], ":")
    var/px = (text2num(x_parts[1]) - 1) * world.icon_size + (x_parts.len > 1 ? text2num(x_parts[2]) : 1)
    var/py = (text2num(y_parts[1]) - 1) * world.icon_size + (y_parts.len > 1 ? text2num(y_parts[2]) : 1)
    px = max(1, min(px, view_width * world.icon_size - menu_width))
    py = max(row_height * choices.len + 1, min(py, view_height * world.icon_size))
    context_target = target
    context_entries = list()
    for(var/i in 1 to choices.len)
        var/obj/context_menu/entry = first_row
        if(i > 1)
            entry = new
            entry.menu_owner = src
            entry.name = choices[i]
            entry.row_place = i == choices.len ? "bottom" : "middle"
            entry.menu_font_family = text_font_family
            entry.Configure(menu_font_size, zoom, text_width, text_height, length(longest))
        var/y_offset = py - 1 - row_height * i
        entry.screen_loc = "1:[px - 1],1:[y_offset]"
        context_entries += entry
        screen += entry
    SetContextHover(0)

/client/proc/RunContextAction(action)
    var/mob/player/person = mob
    if(istype(person) && person.IsDown())
        CloseContextMenu()
        return
    if(action == "Look at")
        LookAtContextTarget()
        return
    var/atom/target = context_target
    CloseContextMenu()
    if(action == "Search" && target)
        OpenSearch(TargetTurf(target))
        return
    if(action == "Nevermind" || !target || !istype(mob, /mob/player))
        return
    target.DoContextAction(action, mob)

/client/proc/LookAtContextTarget()
    var/atom/target = context_target
    CloseContextMenu()
    if(!target || !istype(mob, /mob/player) || !TargetTurf(target))
        return
    var/mob/player/viewer = mob
    // The sense zone and the dead zone can be pointed at, but not looked at.
    if(viewer.SightLevel(target) != SIGHT_FULL)
        src.ChatLine("Look at what? I don't have eyes on the back of my head.")
        return
    // The target may have moved out of sight while the menu was open.
    if(istype(target, /atom/movable) && !viewer.CanSee(target))
        src.ChatLine("You can't see that any more.")
        return
    src.ChatLine(target.LookText())
    if(istype(target, /mob/player))
        var/mob/player/other = target
        if(other.is_disconnected)
            src.ChatLine("[other.NameMarkup()] is unresponsive and may come back later.")
    // A ghost looks without anyone noticing.
    if(viewer.is_ghosting)
        return
    var/subject = ismob(target) ? target.NameMarkup() : "the [html_encode(lowertext(target.name))]"
    viewer.ShowToWatchers("[viewer.NameMarkup()] is looking at [subject], searching for something.", viewer)

/client/verb/DismissContextMenu()
    set name = ".dismiss-context-menu"
    set hidden = 1
    CloseContextMenu()
// A fresh token cancels an older timer on re-entry, reopening, or dismissal.
/client/proc/SetContextHover(is_inside)
    context_hover = is_inside
    context_timer_token++
    if(is_inside || !context_entries)
        return
    var/timer_token = context_timer_token
    spawn(30)
        if(context_entries && !context_hover && context_timer_token == timer_token)
            CloseContextMenu()
