// Persistent Universe: a world without rounds. Included by Login.dm.
//
//   Lobby     Everyone votes between Rounds and Persistent Universe, and on which
//             Universe opens. The votes are counted when the lobby countdown ends.
//             A tie or no votes mean Rounds, and the Universe played last.
//   Universe  Nothing in Round.dm that belongs to a round happens: no timer, no
//             vote on another hour, no ending. Players come and go as they like.
//   End       The players can vote to end it, with two thirds of everyone in it.
//             It is saved, see WorldSave.dm, and everybody is back in the menu,
//             where the next vote begins. Next time it goes on from there.
//
// The host and full admins have the window "Server Mode", also on the title
// screen. There they can switch at any time, and lock a mode or a Universe. A lock
// beats every vote and stays until someone removes it.
//
// In the code, a saved Universe is called "world". What players read comes from
// WorldNames.dm.
#include "WorldNames.dm"
#include "Admin.dm"
#include "Round.dm"
#include "WorldSave.dm"

#define SERVER_MODE_FILE "config/server_mode.txt"
// Only exists while the server restarts.
#define RETURN_FILE "data/return_to_menu.json"

// Tenths of a real second, like the times in Round.dm.
// Between the message that everyone goes to the menu and the cut.
#define MENU_WARNING 150
#define END_VOTE_LENGTH 1200
// After a vote that failed.
#define END_VOTE_PAUSE 6000
// Bodies of players who left stay this long. After that the world remembers
// where they were, but nobody stares into space there for days.
#define EMPTY_BODY_TIME 18000

// The kinds of rounds. 1 can be chosen, 0 is shown in grey. With more than one
// that can be chosen, the players vote on them and admins can lock one. The code
// of a new kind asks for game_round.round_type.
/proc/RoundTypes()
    var/static/list/types = list(
        "Peaceful" = 1,
        "Unknown 1" = 0,
        "Unknown 2" = 0)
    return types

/proc/OpenRoundTypes()
    var/list/all = RoundTypes()
    var/list/open = list()
    for(var/type_name in all)
        if(all[type_name])
            open += type_name
    return open

/proc/ModeName(mode)
    return mode == MODE_PERSISTENT ? MODE_TITLE : "Rounds"

/datum/game_round
    // This world has no rounds until the server restarts.
    var/is_persistent = 0
    // MODE_ROUNDS, MODE_PERSISTENT or null for none.
    var/locked_mode
    // One of RoundTypes(). The other is an admin's lock, or null.
    var/round_type
    var/locked_type
    // An admin's choice for this start only, and the one for the next start.
    var/forced_mode
    var/next_mode
    // When everyone goes to the menu, or 0.
    var/restart_time = 0
    // The players decided that, not an admin.
    var/is_voted_restart = 0
    // When the vote to end the world closes, or 0 without one.
    var/end_vote_end = 0
    var/next_end_vote = 0
    // ckey = "end" or "stay"
    var/list/end_votes
    // Players who come back from a world that was cut off. They skip the intro.
    var/list/returning

// ---- The vote in the lobby

/mob/lobby
    // MODE_ROUNDS, MODE_PERSISTENT or nothing. Leaves together with its player.
    var/tmp/mode_vote
    // The number of a Universe.
    var/tmp/world_vote = 0
    // One of RoundTypes().
    var/tmp/type_vote

/datum/game_round/proc/ModeVotes()
    var/list/count = list(MODE_ROUNDS = 0, MODE_PERSISTENT = 0)
    for(var/mob/lobby/person in world)
        if(person.client && person.mode_vote)
            count[person.mode_vote]++
    return count

// What the lobby leads to. A lock and an admin's choice beat all votes.
/datum/game_round/proc/PersistentIsNext()
    var/rule = locked_mode || forced_mode
    if(rule)
        return rule == MODE_PERSISTENT
    var/list/count = ModeVotes()
    return count[MODE_PERSISTENT] > count[MODE_ROUNDS]

/client/proc/VoteMode(choice)
    var/mob/lobby/lobby = mob
    if(!istype(lobby) || game_round.state != ROUND_LOBBY || !(choice in list(MODE_ROUNDS, MODE_PERSISTENT)))
        return
    lobby.mode_vote = choice
    game_round.UpdateLobby()

/client/proc/VoteType(type_name)
    var/mob/lobby/lobby = mob
    if(!istype(lobby) || game_round.state != ROUND_LOBBY || !(type_name in OpenRoundTypes()) || game_round.locked_type || (game_round.locked_mode || game_round.forced_mode) == MODE_PERSISTENT)
        return
    lobby.type_vote = type_name
    if(!lobby.mode_vote)
        lobby.mode_vote = MODE_ROUNDS
    game_round.UpdateLobby()

/datum/game_round/proc/TypeVotes()
    var/list/votes = list()
    for(var/type_name in RoundTypes())
        votes[type_name] = 0
    for(var/mob/lobby/person in world)
        if(person.client && person.type_vote)
            votes[person.type_vote]++
    return votes

// The lock, the most votes, or the first one that can be chosen.
/datum/game_round/proc/NextRoundType()
    var/list/open = OpenRoundTypes()
    if(locked_type in open)
        return locked_type
    var/list/votes = TypeVotes()
    var/best = open[1]
    for(var/type_name in open)
        if(votes[type_name] > votes[best])
            best = type_name
    return best

/client/proc/VoteWorld(number)
    var/mob/lobby/lobby = mob
    if(!istype(lobby) || game_round.state != ROUND_LOBBY || !world_save.IsSlot(number) || world_save.locked_slot || (game_round.locked_mode || game_round.forced_mode) == MODE_ROUNDS)
        return
    var/list/worlds = world_save.Worlds()
    if(!worlds[number])
        return
    lobby.world_vote = number
    // Whoever picks one wants to play there.
    if(!lobby.mode_vote)
        lobby.mode_vote = MODE_PERSISTENT
    game_round.UpdateLobby()

// What the title screen and the character creator show about it.
/datum/game_round/proc/AddModeState(client/viewer, list/data)
    var/mob/lobby/lobby = viewer.mob
    data["votes"] = ModeVotes()
    data["my_vote"] = istype(lobby) ? lobby.mode_vote : null
    data["persistent"] = is_persistent
    data["locked"] = locked_mode
    data["forced"] = state == ROUND_LOBBY ? forced_mode : null
    data["may_set"] = viewer.may_set_mode
    // The one that opens next, or the open one. Null if it is not made yet.
    var/list/worlds = world_save.Worlds()
    var/list/next = worlds[world_save.NextSlot()]
    if(is_persistent)
        next = list("name" = world_save.name, "day" = "")
    data["world"] = next
    var/list/open_types = OpenRoundTypes()
    var/list/type_votes = TypeVotes()
    var/list/types = list()
    for(var/type_name in RoundTypes())
        types[++types.len] = list("slot" = type_name, "name" = type_name, "votes" = type_votes[type_name], "closed" = !(type_name in open_types))
    data["types"] = types
    // The only one is always the chosen one.
    data["my_type"] = open_types.len == 1 ? open_types[1] : istype(lobby) ? lobby.type_vote : null
    data["locked_type"] = (locked_type in open_types) ? locked_type : null
    // A choice needs at least two.
    var/list/choices = list()
    var/list/votes = world_save.WorldVotes()
    for(var/number in 1 to MAX_WORLDS)
        var/list/entry = worlds[number]
        if(entry)
            choices[++choices.len] = list("slot" = number, "name" = entry["name"], "day" = entry["day"], "votes" = votes[number])
    data["worlds"] = choices.len > 1 ? choices : list()
    data["my_world"] = istype(lobby) ? lobby.world_vote : 0
    data["locked_world"] = world_save.LockedSlot()

// ---- The start

/datum/game_round/proc/PrepareStart()
    LoadServerMode()
    world_save.LoadLock()
    if(fexists(RETURN_FILE))
        var/list/note
        try
            note = json_decode(file2text(RETURN_FILE))
        catch
        fdel(RETURN_FILE)
        if(istype(note, /list))
            forced_mode = note["mode"]
            returning = note["players"]
            world_save.next_slot = note["slot"]
    // The doors need a moment to find their places.
    sleep(2)
    world_save.RememberMap()
    if((locked_mode || forced_mode) == MODE_PERSISTENT)
        Start(1)
        UpdateLobby()

/datum/game_round/proc/LoadServerMode()
    if(!fexists(SERVER_MODE_FILE))
        // So the host of a server without a window finds something to edit.
        SaveServerMode()
        return
    for(var/line in splittext(file2text(SERVER_MODE_FILE), "\n"))
        line = trimtext(line)
        if(copytext(line, 1, 2) != "#" && (ckey(line) in list(MODE_ROUNDS, MODE_PERSISTENT)))
            locked_mode = ckey(line)
        if(findtext(line, "round type:") == 1)
            locked_type = trimtext(copytext(line, 12))

/datum/game_round/proc/SaveServerMode()
    var/list/lines = list(
        "# How this server starts. Lines starting with # are ignored.",
        "#   vote         The players vote between Rounds and [MODE_TITLE].",
        "#   rounds       Locked to Rounds, without a vote.",
        "#   persistent   Locked to [MODE_TITLE], without a vote.",
        "# The host and the admins can also change this in the game: Server Mode.",
        locked_mode || "vote")
    if(locked_type)
        lines += "round type: [locked_type]"
    fdel(SERVER_MODE_FILE)
    text2file(jointext(lines, "\n"), SERVER_MODE_FILE)

// ---- Ending the world, or cutting a round short: everyone goes to the menu

/datum/game_round/proc/EndSoon(mode)
    next_mode = mode
    restart_time = world.time + MENU_WARNING
    end_vote_end = 0
    var/ending = is_persistent ? "This [UNIVERSE] is saved and closes in [MENU_WARNING / 10] seconds." : "This round is cut short in [MENU_WARNING / 10] seconds."
    Tell("[ending] Everyone returns to the menu[mode ? ", and [ModeName(mode)] is next" : ""].")

/datum/game_round/proc/CancelEnd()
    if(!restart_time)
        return
    restart_time = 0
    next_mode = null
    is_voted_restart = 0
    // A flushed world that goes on is saved again.
    world_save.is_closed = 0
    world_save.next_slot = 0
    Tell(is_persistent ? "This [UNIVERSE] goes on after all." : "The round goes on after all.")

// Called while the server restarts, see WorldSave.dm.
/datum/game_round/proc/RememberMenu()
    fdel(RETURN_FILE)
    if(!is_persistent && !next_mode)
        return
    var/list/players = list()
    // A round that ended by itself begins again with the intro.
    if(is_persistent || state == ROUND_RUNNING)
        for(var/client/player)
            players += player.ckey
    text2file(json_encode(list("mode" = next_mode, "players" = players, "slot" = world_save.next_slot)), RETURN_FILE)

/datum/game_round/proc/CheckMode()
    if(restart_time && world.time >= restart_time)
        world.Reboot()
        return
    // In time before the restart, which does not like windows that are closing.
    if(restart_time && world.time >= restart_time - 30)
        for(var/client/player)
            player.CloseWindow("admin_mode")
    if(!is_persistent)
        return
    if(end_vote_end)
        CountEndVotes()
    for(var/mob/player/body in world)
        if(body.is_disconnected && !body.client && world.time >= body.disconnect_time + EMPTY_BODY_TIME)
            world_save.KeepPlayer(body)
            del(body)
    if(world.time >= world_save.next_save)
        world_save.Save()

// ---- The players' vote to end the world

/datum/game_round/proc/PeopleInWorld()
    . = 0
    for(var/client/player)
        if(istype(player.mob, /mob/player))
            .++

// Two thirds of everyone in the world, not only of those who vote.
/datum/game_round/proc/EndVotesNeeded()
    return max(1, -round(-PeopleInWorld() * 2 / 3))

/datum/game_round/proc/EndVotes()
    . = 0
    for(var/client/player)
        if(istype(player.mob, /mob/player) && end_votes[player.ckey] == "end")
            .++

/mob/player/proc/VoteToEnd()
    set name = "Vote to End " + UNIVERSE
    set category = UNIVERSE
    if(!client || !game_round.is_persistent || game_round.locked_mode == MODE_PERSISTENT || game_round.restart_time)
        return
    if(game_round.end_vote_end)
        game_round.EndVote(client, "end")
        return
    if(world.time < game_round.next_end_vote)
        ChatLine("The last vote has only just failed. You can start another one in [DurationText(game_round.next_end_vote - world.time)].")
        return
    if(client.AskButtons("Start a vote to end this [UNIVERSE]? If two thirds of the players agree, it is saved and everyone returns to the menu, where you can vote for Rounds.", "Vote to End [UNIVERSE]", list("Start the vote", "Cancel")) != "Start the vote")
        return
    if(!client || game_round.locked_mode == MODE_PERSISTENT || game_round.restart_time || world.time < game_round.next_end_vote)
        return
    if(!game_round.end_vote_end)
        game_round.StartEndVote(client)
    game_round.EndVote(client, "end")

/datum/game_round/proc/StartEndVote(client/starter)
    end_votes = list()
    end_vote_end = world.time + END_VOTE_LENGTH
    for(var/client/voter)
        if(voter == starter || !istype(voter.mob, /mob/player))
            continue
        var/link = "byond://?src=\ref[voter];end_vote="
        voter.ChatLine("<div class='announcement'><b>[uppertext(MODE_TITLE)]</b><br>[starter.mob.NameMarkup()] would like to end this [UNIVERSE] for now. It is saved, and everyone returns to the menu. This needs [EndVotesNeeded()] of [PeopleInWorld()] players within [DurationText(END_VOTE_LENGTH)].<br><a href='[link]end'>End it</a> &nbsp; <a href='[link]stay'>Stay</a></div>")

/datum/game_round/proc/EndVote(client/voter, choice)
    if(!istype(voter.mob, /mob/player) || !(choice in list("end", "stay")))
        return
    if(!end_vote_end)
        voter.ChatLine("There is no vote at the moment.")
        return
    end_votes[voter.ckey] = choice
    voter.ChatLine(choice == "end" ? "You voted to end this [UNIVERSE] for now. [EndVotes()] of [EndVotesNeeded()] votes needed." : "You voted to stay.")
    CountEndVotes()

/datum/game_round/proc/CountEndVotes()
    var/count = EndVotes()
    var/needed = EndVotesNeeded()
    if(count >= needed)
        is_voted_restart = 1
        EndSoon(null)
    else if(world.time >= end_vote_end)
        end_vote_end = 0
        next_end_vote = world.time + END_VOTE_PAUSE
        Tell("The vote is over: [count] of [needed] votes needed. This [UNIVERSE] goes on.")

// ---- Coming and going

// Called for every body its player enters, and again when a lock changes.
/mob/player/proc/ApplyServerMode()
    if(game_round.is_persistent)
        verbs -= /mob/player/verb/RoundTime
        verbs |= /mob/player/proc/ReturnToTitle
        if(game_round.locked_mode == MODE_PERSISTENT)
            verbs -= /mob/player/proc/VoteToEnd
        else
            verbs |= /mob/player/proc/VoteToEnd
    if(client)
        client.UpdateServerVerbs()

/mob/player/proc/ReturnToTitle()
    set name = "Return to Title Screen"
    set category = UNIVERSE
    if(!client || !game_round.is_persistent)
        return
    if(client.AskButtons("Leave this [UNIVERSE]? You can join again whenever you like, and you will be where you are standing now.", "Return to Title Screen", list("Leave", "Stay")) != "Leave")
        return
    if(!client)
        return
    StopGhosting()
    world_save.KeepPlayer(src)
    client.skip_intro = 1
    client.LeaveRound()

/client
    // Coming back from the game, not from outside.
    var/tmp/skip_intro = 0

/client/proc/CheckReturning()
    if(!game_round.returning || !(ckey in game_round.returning))
        return
    game_round.returning -= ckey
    // Someone who connects much later sees the intro again.
    if(world.time < 1200)
        skip_intro = 1

/mob/player
    var/tmp/disconnect_time = 0

// ---- The window for the host and full admins

/client
    // Found out once per title screen, because it reads the list of admins.
    var/tmp/may_set_mode = 0

// The player whose computer runs the server. Needs no entry in admins.txt.
/client/proc/IsHost()
    if(length(world.host))
        return ckey(world.host) == ckey
    // Without a known host, only whoever started the game in Dream Seeker. Not the
    // address 127.0.0.1, because everyone who comes through a tunnel has it.
    return !address

/client/proc/MaySetMode()
    if(IsHost())
        return 1
    // Admin powers are only switched on inside the game.
    return istype(mob, /mob/lobby) ? AdminRankFor(key) >= RANK_ADMIN : HasPower(RANK_ADMIN)

/client/proc/UpdateServerVerbs()
    verbs -= /client/proc/ShowServerMode
    if(istype(mob, /mob/player) && MaySetMode())
        verbs += /client/proc/ShowServerMode
    // These tools also work on the title screen, see Alignment.dm and Competency.dm.
    var/static/list/character_verbs = list(/client/proc/SetParagonRenegade, /client/proc/ChangeCompetency)
    verbs -= character_verbs
    if(MaySetMode())
        verbs += character_verbs
    RefreshPanel()

/client/proc/ModeCard(title, text, buttons)
    return "<div class='card'><span class='title'><b>[title]</b><br><small>[text]</small></span>[buttons]</div>"

// With a question, the button wants a second click.
/client/proc/ModeButton(action, label, question = "", is_active = 0, slot = 0)
    var/link = "location.href='byond://?src=\ref[src];server_mode=[action];slot=[slot]'"
    if(question)
        link = "if(this.dataset.sure){[link]}else{this.dataset.sure='1';this.textContent='[question]'}"
    return "<button type='button'[is_active ? " class='active'" : ""] onclick=\"[link]\">[label]</button>"

/client
    var/tmp/shows_worlds = 0

/client/proc/ShowServerMode()
    set name = "Server Mode"
    set category = "Admin"
    if(!MaySetMode())
        return
    var/content = "<footer style='margin:0 0 14px'>[ModeButton("show", "Mode", "", !shows_worlds)][ModeButton("worlds", UNIVERSES, "", shows_worlds)]</footer>"
    content += shows_worlds ? WorldCards() : ModeCards()
    AdminWindow("admin_mode", "Server Mode", content, 1000, 800)

/client/proc/ModeCards()
    var/lock = game_round.locked_mode
    var/content = "<h2>At every start</h2>"
    content += ModeCard("Players vote", "Everyone in the lobby chooses between Rounds and [MODE_TITLE]. The majority decides.", ModeButton("vote", lock ? "Use" : "Active", "", !lock))
    content += ModeCard("Rounds", "No vote. After each round, the next one begins.", ModeButton(MODE_ROUNDS, lock == MODE_ROUNDS ? "Locked" : "Lock", "", lock == MODE_ROUNDS))
    content += ModeCard(MODE_TITLE, "No vote. It never ends, and goes on by itself after a restart.", ModeButton(MODE_PERSISTENT, lock == MODE_PERSISTENT ? "Locked" : "Lock", "", lock == MODE_PERSISTENT))
    var/list/open_types = OpenRoundTypes()
    if(open_types.len > 1)
        content += "<h2>Kind of round</h2>"
        for(var/i in 1 to open_types.len)
            var/is_locked = game_round.locked_type == open_types[i]
            content += ModeCard(open_types[i], is_locked ? "No vote on the kind of round." : "", ModeButton("lock_type", is_locked ? "Locked" : "Lock", "", is_locked, i))
    content += "<h2>Right now</h2>"
    if(game_round.restart_time)
        content += ModeCard("Everyone is about to return to the menu", "Only a few seconds are left.", ModeButton("cancel", "Cancel"))
    else if(game_round.is_persistent)
        content += ModeCard("[html_encode(world_save.name)] is open", "Ending it saves everything and returns everyone to the menu.", ModeButton("end", lock == MODE_PERSISTENT ? "Save and restart" : "Save and end", "Really?"))
        if(lock != MODE_PERSISTENT)
            content += ModeCard("Switch to Rounds", "The same, but Rounds is next without a vote.", ModeButton("to_rounds", "Switch", "Really?"))
    else if(game_round.state == ROUND_LOBBY)
        if(lock)
            content += "<p>The lobby is open. [ModeName(lock)] is next.</p>"
        else
            content += ModeCard("Decide this vote yourself", "For this start only. [MODE_TITLE] opens at once.", ModeButton("to_rounds", "Rounds", "", game_round.forced_mode == MODE_ROUNDS) + ModeButton("to_persistent", MODE_TITLE))
    else if(game_round.state == ROUND_RUNNING)
        if(lock == MODE_ROUNDS)
            content += "<p>A round is running. Unlock Rounds first to switch to [MODE_TITLE].</p>"
        else
            content += ModeCard("Switch to [MODE_TITLE]", "Cuts this round short, without the ending. Everyone returns to the menu and can join from there.", ModeButton("to_persistent", "Switch", "Really?"))
    else
        content += "<p>The round is over. The next start comes by itself.</p>"
    return content

/client/proc/WorldCards()
    var/list/all = world_save.Worlds()
    var/next = world_save.NextSlot()
    var/content = "<p>The players vote on which [UNIVERSE] opens, unless you lock one. Without votes, it is the one played last. Each keeps its own places, doors and clock.</p>"
    for(var/number in 1 to MAX_WORLDS)
        var/list/entry = all[number]
        var/is_open = number == world_save.slot && !world_save.is_closed
        var/buttons = ""
        if(!entry && !is_open)
            if(fexists(WorldFile(number, SAVE_FLUSHED)))
                buttons += ModeButton("bring_back", "Bring back the flushed one", "", 0, number)
            buttons += ModeButton("import", "Import", "", 0, number) + ModeButton("create", "Create", "", 0, number)
            content += ModeCard("[number]. Empty", "", buttons)
            continue
        var/text = is_open ? "Open now, [GalacticTimeText()]" : "[html_encode(entry["clock"])] | Last played [html_encode(entry["date"])]"
        if(number == next && !game_round.is_persistent)
            text += " | Opens next"
        if(!is_open && game_round.state <= ROUND_RUNNING && game_round.locked_mode != MODE_ROUNDS)
            buttons += ModeButton("open", "Open now", game_round.state == ROUND_RUNNING ? "End this one?" : "", 0, number)
        var/is_locked = world_save.LockedSlot() == number
        buttons += ModeButton("lock_world", is_locked ? "Locked" : "Lock", "", is_locked, number)
        buttons += ModeButton("rename", "Rename", "", 0, number) + ModeButton("flush", "Flush", "Really flush?", 0, number)
        content += ModeCard("[number]. [html_encode(is_open ? world_save.name : entry["name"])]", text, buttons)
    return content

/client/proc/HandleServerMode(action, number)
    if(!MaySetMode())
        return
    var/datum/game_round/game = game_round
    var/lock = game.locked_mode
    switch(action)
        if("vote", MODE_ROUNDS, MODE_PERSISTENT)
            LockMode(action == "vote" ? null : action)
        if("cancel")
            if(game.restart_time)
                LogAdmin("cancelled the return to the menu")
                game.CancelEnd()
        if("end")
            if(game.is_persistent && !game.restart_time)
                LogAdmin("ended the [UNIVERSE]")
                game.EndSoon(null)
        if("to_rounds")
            if(lock != MODE_PERSISTENT)
                SwitchMode(MODE_ROUNDS)
        if("to_persistent")
            if(lock != MODE_ROUNDS)
                SwitchMode(MODE_PERSISTENT)
        if("lock_type")
            var/list/open_types = OpenRoundTypes()
            if(!isnum(number) || number != round(number) || number < 1 || number > open_types.len)
                return
            game.locked_type = game.locked_type == open_types[number] ? null : open_types[number]
            game.SaveServerMode()
            LogAdmin(game.locked_type ? "locked the kind of round to [game.locked_type]" : "unlocked the kind of round")
            game.UpdateLobby()
        if("show")
            shows_worlds = 0
        if("worlds")
            shows_worlds = 1
        else
            if(!world_save.IsSlot(number) || !HandleWorld(action, number))
                return
            game.UpdateLobby()
    ShowServerMode()

/client/proc/AskWorldName(number, old_name)
    var/new_name = AskText("What is this [UNIVERSE] called? Up to [MAX_WORLD_NAME] characters.", "[UNIVERSE] [number]", old_name)
    if(isnull(new_name) || !MaySetMode())
        return null
    return CleanWorldName(new_name)

/client/proc/HandleWorld(action, number)
    var/datum/game_round/game = game_round
    var/list/all = world_save.Worlds()
    var/list/entry = all[number]
    var/is_open = number == world_save.slot
    switch(action)
        if("create")
            var/new_name = AskWorldName(number, "[UNIVERSE] [number]")
            if(!length(new_name) || all[number])
                return 0
            world_save.Create(number, new_name)
            LogAdmin("created the [UNIVERSE] [number], [new_name]")
        if("rename")
            if(!entry && !is_open)
                return 0
            var/new_name = AskWorldName(number, is_open ? world_save.name : entry["name"])
            if(!length(new_name) || !(all[number] || number == world_save.slot))
                return 0
            world_save.Rename(number, new_name)
            LogAdmin("named the [UNIVERSE] [number] [new_name]")
        if("open")
            if(!entry || is_open || game.restart_time || game.locked_mode == MODE_ROUNDS || game.state > ROUND_RUNNING)
                return 0
            LogAdmin("opened the [UNIVERSE] [number], [entry["name"]]")
            world_save.next_slot = number
            if(game.state == ROUND_LOBBY)
                game.Start(1)
            else
                game.EndSoon(MODE_PERSISTENT)
        if("lock_world")
            if(!entry && !is_open)
                return 0
            var/is_locked = world_save.LockedSlot() == number
            LogAdmin("[is_locked ? "unlocked" : "locked"] the [UNIVERSE] [number]")
            world_save.SetLock(is_locked ? 0 : number)
        if("import")
            if(!ImportWorld(number))
                return 0
        if("flush")
            if(!entry && !is_open)
                return 0
            LogAdmin("flushed the [UNIVERSE] [number], [is_open ? world_save.name : entry["name"]]")
            world_save.Flush(number)
            if(is_open && !game.restart_time)
                game.EndSoon(null)
        if("bring_back")
            world_save.BringBack(number)
            LogAdmin("brought back the [UNIVERSE] [number]")
        else
            return 0
    return 1

/client/proc/SwitchMode(mode)
    var/datum/game_round/game = game_round
    if(game.restart_time)
        return
    if(game.state == ROUND_LOBBY)
        LogAdmin("chose [ModeName(mode)] for this start")
        game.forced_mode = mode
        if(mode == MODE_PERSISTENT)
            game.Start(1)
        game.UpdateLobby()
    else if(game.state == ROUND_RUNNING && (mode == MODE_PERSISTENT) != game.is_persistent)
        LogAdmin("switched the server to [ModeName(mode)]")
        game.EndSoon(mode)

/client/proc/LockMode(mode)
    var/datum/game_round/game = game_round
    if(mode == game.locked_mode)
        return
    LogAdmin(mode ? "locked the server to [ModeName(mode)]" : "unlocked the server mode")
    game.locked_mode = mode
    game.SaveServerMode()
    if(mode == MODE_PERSISTENT)
        // The lock beats a vote that is running or has just been won.
        if(game.end_vote_end)
            game.end_vote_end = 0
            game.Tell("The vote is off.")
        if(game.is_voted_restart)
            game.CancelEnd()
    if(mode && game.next_mode)
        game.next_mode = mode
    if(mode)
        game.Tell("An admin has locked this server to [ModeName(mode)].")
    else
        game.Tell("The server mode is no longer locked. The players vote on it in the lobby.")
    if(mode == MODE_PERSISTENT && game.state == ROUND_LOBBY)
        game.Start(1)
    for(var/mob/player/person in world)
        person.ApplyServerMode()
    game.UpdateLobby()