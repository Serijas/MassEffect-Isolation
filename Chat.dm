// Loaded first, because the files after this use their settings.
#include "Vision.dm"
#include "Gestures.dm"

// Roleplay chat. command_text keeps the raw line, so quotes survive.
#define CHAT_SAY "say"
#define CHAT_WHISPER "whisper"
#define CHAT_SHOUT "shout"
#define CHAT_EMOTE "emote"

// Distances in tiles.
#define TALK_RANGE 5
#define WHISPER_RANGE 1
#define WHISPER_FRAGMENT_RANGE 3
#define SHOUT_RANGE 10

#define MAX_CHAT_LENGTH 1024

/mob/player/verb/Say(message as command_text)
    set name = "Say"
    set category = "Communication"
    SendRoleplay(message, CHAT_SAY)

/mob/player/verb/Whisper(message as command_text)
    set name = "Whisper"
    set category = "Communication"
    SendRoleplay(message, CHAT_WHISPER)

/mob/player/verb/Shout(message as command_text)
    set name = "Shout"
    set category = "Communication"
    SendRoleplay(message, CHAT_SHOUT)

/mob/player/verb/Emote(message as command_text)
    set name = "Emote"
    set category = "Communication"
    SendRoleplay(message, CHAT_EMOTE)

/mob/player/verb/LocalOutOfCharacter(message as command_text)
    set name = "LOOC"
    set category = "Out of Character"
    SendOutOfCharacter(message, 1)

/mob/player/verb/OutOfCharacter(message as command_text)
    set name = "OOC"
    set category = "Out of Character"
    SendOutOfCharacter(message, 0)

/mob/player/proc/SendOutOfCharacter(message, is_local)
    var/body = CleanChatInput(message)
    if(copytext(body, 1, 2) == "\"")
        body = trimtext(replacetext(body, "\"", ""))
    if(!length(body))
        return
    var/line = "<span class='ooc'>[is_local ? "LOOC" : "OOC"] [NameMarkup()]: [StyleChatText(body, 0)]</span>"
    var/list/nearby = hearers(TALK_RANGE, src)
    for(var/mob/player/reader in world)
        if(reader.client && (!is_local || reader == src || (reader in nearby)))
            reader.ChatLine(line)

/mob/player/proc/SendRoleplay(message, mode)
    if(is_ghosting)
        ChatLine("Nobody can hear a ghost. Turn Ghost off first, or use OOC.")
        return
    if(IsDown())
        ChatLine("You are not conscious. OOC still works.")
        return
    var/body = CleanChatInput(message)
    if((mode == CHAT_SAY || mode == CHAT_EMOTE) && IsQuickEmote(body))
        QuickEmote(QuickEmoteName(body))
        return
    // How loud speech is unless asterisks inside the quotes say otherwise.
    var/volume = mode == CHAT_EMOTE ? CHAT_SAY : mode
    // "#" whispers and "!" shouts, with or without an opening quote.
    if(mode == CHAT_SAY)
        var/position = copytext(body, 1, 2) == "\"" ? 2 : 1
        var/prefix = copytext(body, position, position + 1)
        if(prefix == "#" || prefix == "!")
            volume = prefix == "#" ? CHAT_WHISPER : CHAT_SHOUT
            body = copytext(body, 1, position) + trimtext(copytext(body, position + 1))
    if(mode != CHAT_EMOTE && StartsAsEmote(body))
        mode = CHAT_EMOTE
        body = trimtext(copytext(body, 2))
    var/list/segments = ParseRoleplay(body, mode, volume)
    if(!segments.len)
        return

    var/has_shout = 0
    for(var/list/segment in segments)
        if(segment[1] == CHAT_SHOUT)
            has_shout = 1

    // What is left for someone who hears this but is facing away.
    var/list/speech_only = list()
    for(var/list/segment in segments)
        if(segment[1])
            speech_only[++speech_only.len] = segment

    // Walls block these.
    var/list/in_view = hearers(TALK_RANGE, src)
    var/list/in_shout_view = has_shout ? hearers(SHOUT_RANGE, src) : in_view
    for(var/mob/player/reader in world)
        if(!reader.client)
            continue
        var/distance = get_dist(src, reader)
        var/is_near = reader == src || (reader in in_view)
        if(is_near || (reader in in_shout_view))
            // Percent of letters lost for each volume; -1 cannot be heard.
            var/list/clarity = list()
            clarity[CHAT_SAY] = is_near ? 0 : -1
            clarity[CHAT_SHOUT] = 0
            if(reader == src || (is_near && distance <= WHISPER_RANGE))
                clarity[CHAT_WHISPER] = 0
            else if(is_near && distance <= WHISPER_FRAGMENT_RANGE)
                clarity[CHAT_WHISPER] = 55
            else
                clarity[CHAT_WHISPER] = -1
            if(reader.SightLevel(src) != SIGHT_NONE)
                reader.ChatLine(RoleplayLine(segments, mode, clarity))
                continue
            // Behind their back: they know the voice, but see none of the actions.
            var/hears_something = 0
            for(var/list/segment in speech_only)
                if(clarity[segment[1]] >= 0)
                    hears_something = 1
            if(hears_something)
                reader.ChatLine(RoleplayLine(speech_only, CHAT_SAY, clarity, " behind you"))
        else
            var/muffled = ThroughDoorLine(segments, reader)
            if(muffled)
                reader.ChatLine(muffled)
            else if(has_shout && loc && reader.loc && reader.z == z && distance <= SHOUT_RANGE)
                // Behind a wall: shouted words only, without seeing who shouts.
                reader.ChatLine(MuffledShout(segments))

// What a listener on the other side of a closed door makes out, or null.
/mob/player/proc/ThroughDoorLine(list/segments, mob/player/reader)
    if(!loc || !reader.loc || reader.z != z)
        return null
    var/obj/door/door
    for(var/obj/door/other in all_doors)
        if(!other.opacity || other.z != z || other.Distance(src) + other.Distance(reader) > TALK_RANGE + 1)
            continue
        var/list/both_sides = hearers(TALK_RANGE, other)
        if((src in both_sides) && (reader in both_sides))
            door = other
            break
    if(!door)
        return null
    // An ear at the door catches much more.
    var/is_listening = door.Distance(reader) <= 1
    var/list/lost = list()
    lost[CHAT_SAY] = is_listening ? 20 : 50
    lost[CHAT_SHOUT] = is_listening ? 0 : 15
    lost[CHAT_WHISPER] = (is_listening && door.Distance(src) <= 1) ? 60 : -1
    var/list/heard = list()
    var/list/words = list()
    for(var/list/segment in segments)
        if(segment[1] && lost[segment[1]] >= 0)
            heard[++heard.len] = segment
            words += StyleChatText(GarbleSpeech(segment[2], lost[segment[1]]), 0)
    if(!heard.len)
        return null
    return "A muffled voice [SpeechVerb(heard)] behind the door: \"[jointext(words, " ")]\""

// Single words that play a ready-made emote. Add a line here for a new one, and
// give it a movement in Gestures.dm if it needs one.
/proc/QuickEmotes()
    var/static/list/emotes = list(
        "twitch" = "twitches all of a sudden.",
        "shiver" = "shivers.",
        "flinch" = "flinches.",
        "nod" = "nods.",
        "nodnod" = "nods twice.",
        "stagger" = "starts to stagger.",
        "stand" = "stands up straight.")
    return emotes

// The bare word counts, also as *nod* or /nod. With punctuation or quotation
// marks it is speech, so a character can still say "Stand!"
/proc/QuickEmoteName(body)
    var/static/regex/single_word = regex(@"^\*?([A-Za-z]+)\*?$")
    if(single_word.Find(trimtext("[body]")))
        return lowertext(single_word.group[1])
    return ""

/proc/IsQuickEmote(body)
    var/list/emotes = QuickEmotes()
    var/emote_name = QuickEmoteName(body)
    return length(emote_name) && !!emotes[emote_name]

/mob/player/proc/QuickEmote(emote_name)
    // One at a time and with a pause, so nobody can flood the chat with them.
    // Standing still is always possible, even in the middle of a shiver.
    if((is_gesturing && emote_name != "stand") || world.time < next_quick_emote)
        return
    if(emote_name == "stagger" && stagger_id)
        return
    next_quick_emote = world.time + QUICK_EMOTE_PAUSE
    var/list/emotes = QuickEmotes()
    var/action = emotes[emote_name]
    if(emote_name == "stand" && stagger_id)
        action = "finds their balance again."
    ShowToWatchers("[NameMarkup()] <i>[action]</i>")
    switch(emote_name)
        if("stagger")
            StartStaggering()
        if("stand")
            StandStraight()
        else
            StartGesture(emote_name)

/proc/CleanChatInput(message)
    var/body = "[message]"
    // Treat typographic quotes like plain ones.
    for(var/code in list(8220, 8221, 8222))
        body = replacetext(body, ascii2text(code), "\"")
    return trimtext(copytext_char(trimtext(body), 1, MAX_CHAT_LENGTH + 1))

// True for a line like: *leans in. "Hello."   (one opening asterisk, never closed)
/proc/StartsAsEmote(body)
    if(copytext(body, 1, 2) != "*" || copytext(body, 2, 3) == "*")
        return 0
    var/list/parts = splittext(body, "\"")
    var/outside = ""
    for(var/i in 1 to parts.len)
        if(i % 2)
            outside += parts[i]
    return !findtext(outside, "*", 2)

// Split a line into parts: list(volume, text, quote number). Actions have no
// volume. Parts with the same quote number share one pair of quotation marks.
//   Hello there *waves* how are you?          plain text is speech
//   *leans in* "Look. *They are here.* **Run!**"   whisper and shout inside quotes
//   "Hello," he waves. "Who are you?"         text between quotes is an action
/proc/ParseRoleplay(body, mode, volume)
    var/list/segments = list()
    // The line may open with a quote the player never closed.
    if(mode != CHAT_EMOTE && copytext(body, 1, 2) == "\"" && !findtext(body, "\"", 2))
        AddSpeech(segments, copytext(body, 2), volume, 1, 1)
        return segments
    if(!findtext(body, "\""))
        if(mode == CHAT_EMOTE)
            AddRoleplayPart(segments, null, body)
        else
            AddSpeech(segments, body, volume, 0, 1)
        return segments
    // Between quotes, odd parts are actions and even parts are speech.
    var/list/parts = splittext(body, "\"")
    for(var/i in 1 to parts.len)
        if(i % 2 == 0)
            AddSpeech(segments, parts[i], volume, 1, i)
        else
            // Asterisks around an action are only a marker here.
            AddRoleplayPart(segments, null, mode == CHAT_EMOTE ? parts[i] : replacetext(parts[i], "*", ""))
    return segments

// Inside speech, **double asterisks** shout. *Single ones* whisper within
// quotation marks and are an action in plain text.
/proc/AddSpeech(list/segments, speech, volume, is_quoted, quote_number)
    var/static/regex/marked = regex(@"\*\*([^*]+)\*\*|\*([^*]+)\*")
    var/start = 1
    while(marked.Find(speech, start))
        AddRoleplayPart(segments, volume, copytext(speech, start, marked.index), quote_number)
        if(marked.group[1])
            AddRoleplayPart(segments, CHAT_SHOUT, marked.group[1], quote_number)
        else
            AddRoleplayPart(segments, is_quoted ? CHAT_WHISPER : null, marked.group[2], quote_number)
        start = marked.index + length(marked.match)
    AddRoleplayPart(segments, volume, copytext(speech, start), quote_number)

/proc/AddRoleplayPart(list/segments, volume, part, quote_number = 0)
    part = trimtext(part)
    if(length(part))
        segments[++segments.len] = list(volume, part, quote_number)

/atom/proc/RoleplayLine(list/segments, mode, list/clarity, whereabouts = "")
    // Find out what this listener gets, and whether one volume fits the line.
    var/has_action = 0
    var/hears_speech = 0
    var/line_volume
    var/is_mixed = 0
    for(var/list/segment in segments)
        var/volume = segment[1]
        if(!volume)
            has_action = 1
            continue
        if(clarity[volume] >= 0)
            hears_speech = 1
        if(!line_volume)
            line_volume = volume
        else if(line_volume != volume)
            is_mixed = 1
    if(!has_action && !hears_speech)
        return FormatChatAction("whispers something.")

    var/list/first = segments[1]
    var/speaker = NameMarkup()
    var/speech_verb = SpeechVerb(segments)
    var/line
    var/index = 1
    if(first[1])
        line = mode == CHAT_EMOTE ? "[speaker]:" : "[speaker] [speech_verb][whereabouts]:"
    else
        // "he waves" reads "Name waves"; "his hand shakes" reads "Name's hand shakes".
        var/static/regex/subject = regex(@"^(he|she|it)\s+", "i")
        var/static/regex/possessive = regex(@"^(his|her|its|their)\s+", "i")
        var/action = first[2]
        if(subject.Find(action))
            action = copytext(action, length(subject.match) + 1)
        else if(possessive.Find(action))
            action = copytext(action, length(possessive.match) + 1)
            speaker = NameMarkup("'s")
        line = "[speaker] [StyleChatText(action, 1)]"
        index = 2
        // Speech after an unfinished action still needs a spoken lead-in.
        if(mode != CHAT_EMOTE && segments.len > 1 && !(copytext(action, -1) in list(".", "!", "?", ",", ":")))
            line += " and [speech_verb]:"

    while(index <= segments.len)
        var/list/segment = segments[index]
        if(!segment[1])
            line += "[SpaceBefore(segment[2])][StyleChatText(segment[2], 1)]"
            index++
            continue
        // Collect neighbouring speech that belongs inside the same quotes.
        var/spoken = SpeechPart(segment, clarity, is_mixed)
        index++
        while(index <= segments.len)
            var/list/next = segments[index]
            if(!next[1] || next[3] != segment[3])
                break
            spoken += SpaceBefore(next[2]) + SpeechPart(next, clarity, is_mixed)
            index++
        line += " \"[spoken]\""
    if(!is_mixed && line_volume && line_volume != CHAT_SAY)
        return "<span class='[line_volume]'>[line]</span>"
    return line

/proc/SpeechPart(list/segment, list/clarity, is_mixed)
    var/volume = segment[1]
    var/lost = clarity[volume]
    var/spoken = "..."
    if(lost >= 0)
        spoken = StyleChatText(lost ? GarbleSpeech(segment[2], lost) : segment[2], 0)
    if(is_mixed && volume != CHAT_SAY)
        return "<span class='[volume]'>[spoken]</span>"
    return spoken

// Keep punctuation attached to whatever stands before it.
/proc/SpaceBefore(part)
    return (copytext(part, 1, 2) in list(",", ".", ";", ":", "!", "?")) ? "" : " "

// The first spoken part decides how the line is introduced.
/proc/SpeechVerb(list/segments)
    var/volume
    var/last_speech = ""
    for(var/list/segment in segments)
        if(!segment[1])
            continue
        if(!volume)
            volume = segment[1]
        if(segment[1] == volume)
            last_speech = segment[2]
    if(volume == CHAT_WHISPER)
        return "whispers"
    if(volume == CHAT_SHOUT)
        return "shouts"
    // Ignore a closing emphasis mark, as in _really?_
    switch(copytext(replacetext(last_speech, "_", ""), -1))
        if("?")
            return "asks"
        if("!")
            return "exclaims"
    return "says"

/proc/MuffledShout(list/segments)
    var/list/words = list()
    for(var/list/segment in segments)
        if(segment[1] == CHAT_SHOUT)
            words += StyleChatText(GarbleSpeech(segment[2], 30), 0)
    return "<span class='shout'>A muffled voice shouts: \"[jointext(words, " ")]\"</span>"

// Lose some letters. Spaces, punctuation and emphasis marks always survive.
/proc/GarbleSpeech(speech, chance)
    var/list/result = list()
    for(var/i in 1 to length_char(speech))
        var/letter = copytext_char(speech, i, i + 1)
        if(!findtext(" .,;:!?'-*_", letter) && prob(chance))
            letter = "."
        result += letter
    return jointext(result, "")

/proc/StyleChatText(raw, action)
    // Only the tags produced here can enter chat. Unpaired markers stay literal.
    var/static/regex/emphasis = regex(@"\*\*([^*]+)\*\*|_([^_]+)_|\*([^*]+)\*")
    var/list/pieces = list()
    var/start = 1
    while(emphasis.Find(raw, start))
        pieces += html_encode(copytext(raw, start, emphasis.index))
        if(emphasis.group[1])
            pieces += "<b>[html_encode(emphasis.group[1])]</b>"
        else
            pieces += "<i>[html_encode(emphasis.group[2] || emphasis.group[3])]</i>"
        start = emphasis.index + length(emphasis.match)
    pieces += html_encode(copytext(raw, start))
    var/result = jointext(pieces, "")
    return action ? "<i>[result]</i>" : result

// The chat log and verb panel are web pages, because the native controls cannot
// colour their scroll bars or borders.

// Each page reports in when it has loaded. Until then the plain native chat is
// visible, so no message is lost if a page is slow or cannot start.
/client
    var/tmp/chat_ready = 0
    var/tmp/panel_ready = 0
    var/tmp/line_ready = 0
    var/tmp/status_ready = 0
    var/tmp/windows_loaded = 0
    var/tmp/list/chat_backlog

// Lets the compiler read a verb's settings from the verbs list.
/procpath
    var/name
    var/category
    var/hidden

/client/proc/LoadWindows()
    // The lobby loads them; a reconnecting player skips the lobby.
    if(windows_loaded)
        return
    windows_loaded = 1
    ShowStartCover()
    RestoreDividers()
    src << browse(WidePage(ThemedPage(file2text('ChatWindow.html'))), "window=chatbrowser")
    src << browse(WidePage(ThemedPage(file2text('PanelWindow.html'))), "window=panelbrowser")
    src << browse(WidePage(ThemedPage(file2text('GearWindow.html'))), "window=gearbrowser")
    src << browse(WidePage(ThemedPage(file2text('ChatLine.html'))), "window=linebrowser")
    src << browse(WidePage(ThemedPage(file2text('StatusBar.html'))), "window=statusbrowser")

/client/proc/WindowReady(page)
    if(page == "chat")
        chat_ready = 1
        SendTheme("chatbrowser")
        TellDividers()
        for(var/line in chat_backlog)
            src << output(list2params(list(line)), "chatbrowser:addLine")
        chat_backlog = null
        winset(src, "outputwindow.output", "is-visible=false")
        winset(src, "chatbrowser", "is-visible=true;is-disabled=false")
    else if(page == "panel")
        panel_ready = 1
        SendTheme("panelbrowser")
        TellDividers()
        RefreshPanel()
    else if(page == "gear")
        GearPageReady()
    else if(page == "line")
        line_ready = 1
        SendTheme("linebrowser")
    else if(page == "status")
        status_ready = 1
        SendTheme("statusbrowser")
        ShowStatusBar()
        src << output(list2params(list(GalacticTimeText())), "statusbrowser:setClock")
    else if(page == "title" && title_shown)
        title_ready = 1
        SendTheme("titlebrowser")
        game_round.SendLobbyState(src)
        TellDividers()
        SendSlots()
        PlayTitleMusic()
    else if(page == "departure" && title_shown)
        title_ready = 1
        SendTheme("titlebrowser")
        TellDividers()
        SendSlots()
        StartDeparture()
    else if(page == "creator" && istype(mob, /mob/lobby))
        FillCreator()
    else if(page == "creator_body" && istype(mob, /mob/lobby))
        FillCreatorBody()
    CheckStartCover()

// Send one line of already encoded HTML to the chat.
/client/proc/ChatLine(line)
    if(chat_ready)
        src << output(list2params(list(line)), "chatbrowser:addLine")
        return
    if(!chat_backlog)
        chat_backlog = list()
    if(chat_backlog.len < 200)
        chat_backlog += line
    src << line

/mob/proc/ChatLine(line)
    if(client)
        client.ChatLine(line)

/client/proc/ThemeData()
    var/list/data = style.Copy()
    data["font"] = text_font_family
    data["menu_size"] = "[menu_font_size]px"
    data["chat_size"] = "[chat_font_size]px"
    data["holo_moves"] = holo_moves ? "1" : "0"
    return json_encode(data)

/client/proc/SendTheme(page)
    src << output(list2params(list(ThemeData())), "[page]:setTheme")

// Tab name = list of verb names, for everything the player can use now.
/client/proc/PanelVerbs()
    var/list/tabs = list()
    var/list/available = mob ? mob.verbs.Copy() : list()
    available += verbs.Copy()
    for(var/entry in available)
        var/procpath/command = entry
        if(command.hidden || !istext(command.category) || !length(command.category) || copytext(command.name, 1, 2) == ".")
            continue
        var/list/names = tabs[command.category]
        if(!names)
            names = list()
            tabs[command.category] = names
        names |= command.name
    return tabs

/client/proc/RefreshPanel()
    if(panel_ready)
        src << output(list2params(list(json_encode(PanelVerbs()))), "panelbrowser:setPanel")

/client/proc/RunPanelVerb(verb_name)
    var/list/tabs = PanelVerbs()
    var/is_available = 0
    for(var/tab in tabs)
        if(verb_name in tabs[tab])
            is_available = 1
    if(!is_available)
        return
    if(verb_name in list("Say", "Whisper", "Shout", "Emote", "LOOC", "OOC"))
        // These need text, so open the chat line instead of running them.
        OpenChatLine(verb_name == "Say" ? "" : "/[lowertext(verb_name)] ")
        return
    if(verb_name == "WASD/Arrows")
        // Called directly, because a slash is not safe inside a command.
        var/mob/player/player = mob
        player.SwitchMovementControls()
        return
    winset(src, "mapwindow.map", "focus=true")
    winset(src, null, list("command" = replacetext(verb_name, " ", "-")))

// Windows draws the title bar and menu; they can only be hidden. The status bar
// is our own page, StatusBar.html. The on-status command in Interface.dmf sends
// it the name of whatever is under the mouse, and World.dm sends the time.
/client
    var/tmp/hide_titlebar = 0
    var/tmp/hide_statusbar = 0
    var/tmp/titlebar_is_hidden = 0

/client/proc/ShowStatusBar()
    if(status_ready)
        src << output(hide_statusbar ? "1" : "0", "statusbrowser:setBlank")

/client/proc/ApplyWindowFrame()
    ShowStatusBar()
    if(hide_titlebar == titlebar_is_hidden)
        return
    titlebar_is_hidden = hide_titlebar
    // Windows only recalculates a maximized window when it is maximized again.
    winset(src, "mainwindow", "is-maximized=false")
    if(hide_titlebar)
        winset(src, "mainwindow", "titlebar=false;can-resize=false;menu=")
    else
        winset(src, "mainwindow", "titlebar=true;can-resize=true;menu=menu")
    winset(src, "mainwindow", "is-maximized=true")

/client/verb/ToggleTitlebar()
    set name = ".toggle-titlebar"
    set hidden = 1
    hide_titlebar = !hide_titlebar
    ApplyWindowFrame()
    SaveInterfacePreferences()
    if(style_settings_open)
        ShowStyleSettings()
