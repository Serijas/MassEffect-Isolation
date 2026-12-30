// Admin ranks, tools and the action log. Included by Login.dm.
//
// config/admins.txt holds one BYOND key per line:
//   SomeKey               full Admin
//   SomeKey = Moderator   player tools only
// Everyone listed joins as a normal player and turns the powers on with Readmin.

#define RANK_NONE 0
#define RANK_MODERATOR 1
#define RANK_ADMIN 2

/client
    var/tmp/admin_rank = RANK_NONE
    // True only while the powers are switched on.
    var/tmp/is_admin = 0
    // The remembered choice, saved with the interface preferences.
    var/tmp/admin_on_join = 0
    var/tmp/players_window_open = 0

/mob/player
    var/tmp/is_ghosting = 0
    var/tmp/turf/ghost_origin

/proc/AdminRankFor(player_key)
    if(!player_key || IsGuestAccount(player_key) || !fexists("config/admins.txt"))
        return RANK_NONE
    for(var/line in splittext(file2text("config/admins.txt"), "\n"))
        line = trimtext(line)
        if(!length(line) || copytext(line, 1, 2) == "#")
            continue
        var/list/parts = splittext(line, "=")
        if(ckey(parts[1]) != ckey(player_key))
            continue
        if(parts.len > 1 && ckey(parts[2]) == "moderator")
            return RANK_MODERATOR
        return RANK_ADMIN
    return RANK_NONE

/proc/RankName(rank)
    switch(rank)
        if(RANK_MODERATOR)
            return "Moderator"
        if(RANK_ADMIN)
            return "Admin"
    return "Player"

// ---- Switching powers on and off

/client/proc/SetupAdmin()
    admin_rank = AdminRankFor(key)
    is_admin = 0
    if(admin_rank && admin_on_join)
        is_admin = 1
        LogAdmin("joined with [RankName(admin_rank)] powers on")
    UpdateAdminVerbs()

/client/proc/UpdateAdminVerbs()
    var/static/list/moderator_verbs = list(
        /client/proc/PlayerPanel,
        /client/proc/Announce,
        /client/proc/ToggleGhost,
        /client/proc/ShowAdminLog,
        /client/proc/MenuFontSize,
        /client/proc/ChatFontSize,
        /client/proc/Deadmin)
    var/static/list/admin_verbs = list(/client/proc/SpawnThing, /client/proc/ChangeBody, /client/proc/CombatKit, /client/proc/TrainingDummy, /client/proc/ExtendRound, /client/proc/EndRound)
    verbs -= moderator_verbs
    verbs -= admin_verbs
    verbs -= /client/proc/Readmin
    if(is_admin)
        verbs += moderator_verbs
        if(admin_rank >= RANK_ADMIN)
            verbs += admin_verbs
            if(game_round.is_persistent)
                verbs -= list(/client/proc/ExtendRound, /client/proc/EndRound)
    else if(admin_rank)
        verbs += /client/proc/Readmin
    // Also shows the changes in the panel.
    UpdateServerVerbs()

// Every tool calls this first, and again after waiting for typed input.
/client/proc/HasPower(rank = RANK_MODERATOR)
    return is_admin && admin_rank >= rank && istype(mob, /mob/player)

/client/proc/Readmin()
    set name = "Readmin"
    set category = "Admin"
    // Read the file again, so a removed key loses its powers at once.
    admin_rank = AdminRankFor(key)
    if(admin_rank)
        is_admin = 1
        admin_on_join = 1
        SaveInterfacePreferences()
        LogAdmin("turned [RankName(admin_rank)] powers on")
        ChatLine("<b>[RankName(admin_rank)] powers are on.</b> Use Deadmin to play as a normal player.")
    UpdateAdminVerbs()

/client/proc/Deadmin()
    set name = "Deadmin"
    set category = "Admin"
    if(!is_admin)
        return
    LogAdmin("turned admin powers off")
    is_admin = 0
    admin_on_join = 0
    SaveInterfacePreferences()
    if(istype(mob, /mob/player))
        var/mob/player/player = mob
        player.StopGhosting()
    players_window_open = 0
    CloseWindow("admin_players")
    CloseWindow("admin_log")
    ChatLine("<b>Admin powers are off.</b> You are a normal player until you use Readmin.")
    UpdateAdminVerbs()

// ---- Log

var/global/list/admin_log = list()

/client/proc/LogAdmin(action)
    var/line = "[time2text(world.realtime, "YYYY-MM-DD")] [time2text(world.timeofday, "hh:mm:ss")] | [key][mob ? " ([mob.name])" : ""] [action]"
    admin_log += line
    if(admin_log.len > 300)
        admin_log.Cut(1, 2)
    file("data/logs/admin_[time2text(world.realtime, "YYYY-MM-DD")].log") << line

/client/proc/ShowAdminLog()
    set name = "Admin Log"
    set category = "Admin"
    if(!HasPower())
        return
    var/rows = ""
    // Newest first.
    for(var/i = admin_log.len, i > 0, i--)
        rows += "<div class='log'>[html_encode(admin_log[i])]</div>"
    AdminWindow("admin_log", "Admin Log", rows || "<p>Nothing logged this round.</p>", 940, 560)

/client/proc/AdminWindow(id, title, content, width, height)
    var/page = ThemedPage(file2text('AdminWindow.html'))
    page = replacetext(page, "__TITLE__", uppertext(title))
    page = replacetext(page, "__CONTENT__", content)
    OpenWindow(page, id, title, width, height)

// ---- Players

/client/proc/PlayerPanel()
    set name = "Player Panel"
    set category = "Admin"
    if(!HasPower())
        return
    players_window_open = 1
    var/content = ""
    for(var/mob/player/player in world)
        var/player_ckey = player.ckey
        if(!player_ckey)
            continue
        var/rank = AdminRankFor(player.key)
        var/state = player.client ? "Online" : "Disconnected"
        if(player.client && player.client.is_admin)
            state += ", powers on"
        content += "<div class='card'><span class='title'><b>[html_encode(player.name)]</b> ([html_encode(player.key)])<br><small>[RankName(rank)] | [state] | [player.x], [player.y], [player.z]</small></span>"
        if(player != mob)
            content += AdminButton("goto", player_ckey, "Go to") + AdminButton("bring", player_ckey, "Bring")
            if(CanPunish(player.key))
                if(player.client)
                    content += AdminButton("kick", player_ckey, "Kick")
                if(admin_rank >= RANK_ADMIN)
                    content += AdminButton("ban", player_ckey, "Ban")
        content += "</div>"
    if(admin_rank >= RANK_ADMIN)
        var/list/bans = BanList()
        content += "<h2>Bans ([bans.len])</h2>"
        for(var/banned in bans)
            var/list/ban = bans[banned]
            content += "<div class='card'><span class='title'><b>[html_encode(banned)]</b><br><small>[html_encode(ban["reason"])] | by [html_encode(ban["by"])], [ban["date"]]</small></span>[AdminButton("unban", banned, "Unban")]</div>"
    content += "<footer>[AdminButton("refresh", "", "Refresh")]"
    if(admin_rank >= RANK_ADMIN)
        content += AdminButton("bankey", "", "Ban a key...")
    content += "</footer>"
    AdminWindow("admin_players", "Player Panel", content, 940, 600)

/client/proc/AdminButton(action, target, label)
    return "<button type='button' onclick=\"location.href='byond://?src=\ref[src];admin_action=[action];target=[target]'\">[label]</button>"

// Nobody can remove themselves or someone of equal or higher rank.
/client/proc/CanPunish(target_key)
    return ckey(target_key) != ckey && AdminRankFor(target_key) < admin_rank

/proc/PlayerByCkey(player_ckey)
    if(!player_ckey)
        return null
    for(var/mob/player/player in world)
        if(player.ckey == player_ckey)
            return player
    return null

/client/proc/HandleAdminAction(action, target_ckey)
    if(!HasPower())
        return
    var/mob/player/me = mob
    var/mob/player/target = PlayerByCkey(target_ckey)
    switch(action)
        if("goto")
            if(!target || !isturf(target.loc))
                return
            CloseContextMenu()
            me.loc = me.is_ghosting ? target.loc : FreeTileNear(target.loc)
            me.ResetShuffle()
            me.SightChanged()
            LogAdmin("teleported to [target.name] ([target.key])")
        if("bring")
            if(!target || !isturf(me.loc))
                return
            target.StopGhosting()
            target.loc = FreeTileNear(me.loc)
            target.ResetShuffle()
            target.SightChanged()
            target.ChatLine("You were moved by an admin.")
            LogAdmin("brought [target.name] ([target.key])")
        if("kick")
            if(!target || !target.client || !CanPunish(target.key))
                return
            var/reason = AskText("Reason for kicking [target.key]?", "Kick")
            if(isnull(reason) || !HasPower() || !target || !target.client)
                return
            LogAdmin("kicked [target.name] ([target.key]): [reason]")
            RemoveClient(target.client, "You were kicked. Reason: [reason]")
        if("ban")
            if(target)
                AskBan(target.key)
        if("bankey")
            if(!HasPower(RANK_ADMIN))
                return
            var/target_key = AskText("Which BYOND key?", "Ban a key")
            if(!length(ckey(target_key)))
                return
            AskBan(target_key)
        if("unban")
            if(!HasPower(RANK_ADMIN))
                return
            var/list/bans = BanList()
            if(!bans[target_ckey])
                return
            bans -= target_ckey
            SaveBans()
            LogAdmin("unbanned [target_ckey]")
        if("refresh")
            players_window_open = 1
        else
            return
    if(players_window_open && HasPower())
        PlayerPanel()

/client/proc/AskBan(target_key)
    if(!HasPower(RANK_ADMIN))
        return
    if(!CanPunish(target_key))
        ChatLine("You cannot ban yourself or an admin of the same rank.")
        return
    var/reason = AskText("Reason for banning [target_key]? Leave the window with Cancel to stop.", "Ban")
    if(isnull(reason) || !HasPower(RANK_ADMIN))
        return
    var/list/bans = BanList()
    bans[ckey(target_key)] = list("reason" = reason, "by" = key, "date" = time2text(world.realtime, "YYYY-MM-DD"))
    SaveBans()
    LogAdmin("banned [target_key]: [reason]")
    var/mob/player/target = PlayerByCkey(ckey(target_key))
    if(target && target.client)
        RemoveClient(target.client, "You were banned. Reason: [reason]")

/proc/RemoveClient(client/target, message)
    target << "<b>[html_encode(message)]</b>"
    target.ChatLine("<b>[html_encode(message)]</b>")
    // Give the message a moment to arrive before the connection closes.
    spawn(10)
        if(target)
            del(target)

/proc/FreeTileNear(turf/center)
    for(var/turf/tile in orange(1, center))
        if(SpawnIsFree(tile))
            return tile
    return center

// ---- Bans: ckey = list(reason, by, date)

var/global/list/ban_list

/proc/BanList()
    if(!ban_list)
        if(fexists("data/bans.sav"))
            var/savefile/file = new("data/bans.sav")
            file["bans"] >> ban_list
        if(!istype(ban_list, /list))
            ban_list = list()
    return ban_list

/proc/SaveBans()
    var/savefile/file = new("data/bans.sav")
    file["bans"] << ban_list

// Text to show a banned player, or null. Listed admins cannot be locked out.
/proc/BanMessage(player_key)
    var/list/bans = BanList()
    var/list/ban = bans[ckey(player_key)]
    if(!ban || AdminRankFor(player_key))
        return null
    return "You are banned from this server. Reason: [ban["reason"]]"

// ---- World

/client/proc/Announce()
    set name = "Announce"
    set category = "Admin"
    if(!HasPower())
        return
    var/message = AskMessage("Message to everyone:", "Announce")
    message = trimtext("[message]")
    if(!length(message) || !HasPower())
        return
    LogAdmin("announced: [message]")
    var/line = "<div class='announcement'><b>ANNOUNCEMENT</b><br>[replacetext(html_encode(message), "\n", "<br>")]</div>"
    for(var/mob/player/reader in world)
        reader.ChatLine(line)

/client/proc/SpawnThing()
    set name = "Spawn"
    set category = "Admin"
    if(!HasPower(RANK_ADMIN))
        return
    // New objects and tiles appear here by themselves; helpers do not.
    var/list/choices = list()
    for(var/path in typesof(/obj) + typesof(/turf))
        if(path == /obj || path == /turf || ispath(path, /obj/effect) || ispath(path, /obj/context_menu) || ispath(path, /obj/vision_plane) || ispath(path, /obj/vignette))
            continue
        choices += path
    var/chosen = AskChoice("It appears on the tile in front of you.", "Spawn", choices)
    if(!chosen || !HasPower(RANK_ADMIN))
        return
    var/turf/tile = get_step(mob, mob.dir)
    if(!tile)
        ChatLine("There is no tile in front of you.")
        return
    new chosen(tile)
    LogAdmin("spawned [chosen] at [tile.x], [tile.y], [tile.z]")

/client/proc/ChangeBody()
    set name = "Change Body"
    set category = "Admin"
    if(!HasPower(RANK_ADMIN))
        return
    // Only ask who is meant if there is a choice.
    var/list/people = list()
    for(var/mob/player/person in world)
        if(person.ckey)
            people["[person.name] ([person.key])"] = person
    var/mob/player/target = mob
    if(people.len > 1)
        var/chosen_person = AskChoice("Whose body?", "Change Body", people, "[mob.name] ([key])")
        if(!chosen_person)
            return
        target = people[chosen_person]
    var/list/bodies = PlayableBodies()
    var/chosen_race = AskChoice("Which race?", "Change Body", bodies)
    if(!chosen_race)
        return
    var/list/sexes = bodies[chosen_race]
    var/chosen_sex = sexes[1]
    if(sexes.len > 1)
        chosen_sex = AskChoice("Male or female?", "Change Body", sexes)
    if(!chosen_sex || !target || !HasPower(RANK_ADMIN))
        return
    target.SetBody(chosen_race, chosen_sex)
    LogAdmin("gave [target.name] ([target.key]) the body of a [lowertext(chosen_sex)] [lowertext(chosen_race)]")

/client/proc/ToggleGhost()
    set name = "Ghost"
    set category = "Admin"
    if(!HasPower())
        return
    var/mob/player/player = mob
    if(player.is_ghosting)
        LogAdmin("stopped ghosting")
        player.StopGhosting()
        ChatLine("You are solid and visible again.")
    else
        LogAdmin("started ghosting")
        player.StartGhosting()
        ChatLine("You are ghosting: invisible, silent and able to pass through walls. Use Ghost again to return.")

/mob/player/proc/StartGhosting()
    is_ghosting = 1
    ghost_origin = loc
    density = 0
    invisibility = 90
    see_invisible = 90
    sight |= SEE_TURFS | SEE_MOBS | SEE_OBJS
    alpha = 140
    if(client)
        client.StopVision()

/mob/player/proc/StopGhosting()
    if(!is_ghosting)
        return
    is_ghosting = 0
    // Never become solid inside a wall or another player.
    if(!SpawnIsFree(loc) && ghost_origin)
        loc = ghost_origin
    ghost_origin = null
    density = initial(density)
    invisibility = initial(invisibility)
    see_invisible = initial(see_invisible)
    sight = initial(sight)
    alpha = initial(alpha)
    if(client)
        client.StartVision()
    SightChanged()

// ---- Interface

/client/proc/MenuFontSize()
    set name = "Menu Font Size"
    set category = "Admin"
    if(!HasPower())
        return
    CloseContextMenu()
    var/size = AskNumber("Enter a whole-number menu font size from 8 to 42 pixels. The menu resizes to fit.", "Menu Font Size", menu_font_size)
    if(isnull(size) || !HasPower())
        return
    if(!ValidInterfaceFontSize(size))
        ChatLine("Menu font size must be a whole number between 8 and 42.")
        return
    menu_font_size = size
    ApplyTextPreferences()
    SaveInterfacePreferences()
    if(interface_settings_open)
        ShowInterfaceSettings()
    ChatLine("Menu font size set to [size] pixels.")
    if(!is_typing)
        winset(src, "mapwindow.map", "focus=true")

/client/proc/ChatFontSize()
    set name = "Chat Font Size"
    set category = "Admin"
    if(!HasPower())
        return
    var/size = AskNumber("Enter a whole-number chat font size from 8 to 42 pixels.", "Chat Font Size", chat_font_size)
    if(isnull(size) || !HasPower())
        return
    if(!ValidInterfaceFontSize(size))
        ChatLine("Chat font size must be a whole number between 8 and 42.")
        return
    chat_font_size = size
    ApplyTextPreferences()
    SaveInterfacePreferences()
    if(interface_settings_open)
        ShowInterfaceSettings()
    if(!is_typing)
        winset(src, "mapwindow.map", "focus=true")
