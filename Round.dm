// The round: lobby, timer, extension vote and restart. Included by Login.dm.
//
//   Lobby    Everyone makes a character and votes between Rounds and Persistent
//            Universe, see PersistentWorld.dm. The first "Ready" starts a countdown,
//            which gets short as soon as everybody is ready.
//   Running  Three real hours. Late players join directly. Shortly before the
//            end the players vote on another hour, as often as they like.
//   Ending   The round is over and its music plays, but everyone stays in the
//            game for two more minutes.
//   Departure  Everyone leaves the game and watches DepartureMovie.html.
//   Break    A black screen and time for the character creator. Then the world
//            restarts, and the introduction begins again.
//
// All times are tenths of a real second: 600 is a minute, 36000 an hour.
#include "WorldNames.dm"

#define ROUND_LENGTH 108000
#define ROUND_EXTENSION 36000

#define LOBBY_COUNTDOWN 1200
#define LOBBY_SHORT_COUNTDOWN 50

#define VOTE_BEFORE_END 9000
#define VOTE_LENGTH 1200

#define ENDING_LENGTH 1200
// As long as isolation_departure.ogg. The movie has its own times inside.
#define DEPARTURE_LENGTH 850
#define BREAK_LENGTH 3000

// All music shares one channel, so a new piece always replaces the old one.
#define MUSIC_CHANNEL 1000
#define MUSIC_VOLUME 50
// The song of the introduction plays quieter.
#define INTRO_MUSIC_VOLUME 20
// Silence between two pieces on the title screen.
#define TITLE_MUSIC_PAUSE 600

// In this order, because the code asks for "at least ROUND_DEPARTURE".
#define ROUND_LOBBY 1
#define ROUND_RUNNING 2
#define ROUND_ENDING 3
#define ROUND_DEPARTURE 4
#define ROUND_BREAK 5

var/global/datum/game_round/game_round = new

/datum/game_round
    var/state = ROUND_LOBBY
    // When the countdown ends, or 0 while nobody is ready.
    var/lobby_end = 0
    var/start_time = 0
    // 0 means endless.
    var/end_time = 0
    // When the ending, the departure or the break is over.
    var/phase_end = 0
    // When the vote closes, or 0 without a vote.
    var/vote_end = 0
    var/vote_done = 0
    // ckey = "extend" or "end"
    var/list/votes
    // Minutes before the end that still have to be announced.
    var/list/warnings

/datum/game_round/proc/Run()
    PrepareStart()
    while(1)
        switch(state)
            if(ROUND_LOBBY)
                LobbyChanged()
            if(ROUND_RUNNING)
                CheckTime()
                if(state == ROUND_RUNNING)
                    CheckMode()
            else
                CheckEnding()
        sleep(10)

// ---- Lobby

/datum/game_round/proc/LobbyChanged()
    if(state == ROUND_LOBBY)
        var/waiting = 0
        var/ready = 0
        for(var/mob/lobby/person in world)
            if(person.client)
                waiting++
                if(person.is_ready)
                    ready++
        if(!ready)
            lobby_end = 0
        else
            if(!lobby_end)
                lobby_end = world.time + LOBBY_COUNTDOWN
            if(ready == waiting)
                lobby_end = min(lobby_end, world.time + LOBBY_SHORT_COUNTDOWN)
            if(world.time >= lobby_end)
                Start()
    UpdateLobby()

/datum/game_round/proc/Start(persistent = PersistentIsNext())
    is_persistent = persistent
    state = ROUND_RUNNING
    start_time = world.time
    SetEnd(is_persistent ? 0 : world.time + ROUND_LENGTH)
    if(is_persistent)
        world_save.Load()
    else
        round_type = NextRoundType()
    // Entering deletes the lobby mobs, so make the list first.
    var/list/players = list()
    for(var/mob/lobby/person in world)
        if(person.client && person.is_ready)
            players += person.client
    for(var/client/player in players)
        player.EnterRound()
    if(is_persistent)
        Tell("[html_encode(world_save.name)] is open: [GalacticTimeText()]. It has no end, so come and go as you like.")
    else
        Tell("The round has begun. It lasts [DurationText(ROUND_LENGTH)].")

/datum/game_round/proc/UpdateLobby()
    for(var/client/viewer)
        if(viewer.title_ready)
            SendLobbyState(viewer)

/datum/game_round/proc/SendLobbyState(client/viewer)
    var/waiting = 0
    var/ready = 0
    for(var/mob/lobby/person in world)
        if(person.client)
            waiting++
            if(person.is_ready)
                ready++
    var/list/data = list("waiting" = waiting, "ready" = ready, "seconds" = -1)
    switch(state)
        if(ROUND_LOBBY)
            data["phase"] = "lobby"
            if(lobby_end)
                data["seconds"] = max(0, round((lobby_end - world.time) / 10))
        if(ROUND_RUNNING)
            data["phase"] = "running"
        else
            data["phase"] = "ending"
            data["seconds"] = max(0, round(TimeToRestart() / 10))
    var/mob/lobby/waiting_mob = viewer.mob
    data["is_ready"] = istype(waiting_mob) && waiting_mob.is_ready
    AddModeState(viewer, data)
    if(viewer.title_ready)
        viewer << output(list2params(list(json_encode(data))), "titlebrowser:setLobby")

// ---- Time

/datum/game_round/proc/SetEnd(new_end)
    end_time = new_end
    vote_end = 0
    vote_done = 0
    votes = null
    warnings = list(30, 5, 1)
    // Do not announce a time that has already passed.
    while(end_time && warnings.len && end_time - world.time <= warnings[1] * 600)
        warnings.Cut(1, 2)

/datum/game_round/proc/CheckTime()
    if(!end_time)
        return
    var/left = end_time - world.time
    if(left <= 0)
        End()
        return
    if(vote_end)
        if(world.time >= vote_end)
            CountVotes()
            return
    else if(!vote_done && left <= VOTE_BEFORE_END)
        StartVote()
    if(warnings.len && left <= warnings[1] * 600)
        Tell("The round ends in [DurationText(warnings[1] * 600)].")
        warnings.Cut(1, 2)

/datum/game_round/proc/End()
    if(state != ROUND_RUNNING)
        return
    state = ROUND_ENDING
    phase_end = world.time + ENDING_LENGTH
    vote_end = 0
    Tell("The round is over. The ship departs in [DurationText(ENDING_LENGTH)].")
    for(var/client/listener)
        listener.PlayMusic('isolation_round_end.ogg')
    UpdateLobby()

// ---- After the round

/datum/game_round/proc/CheckEnding()
    if(world.time >= phase_end)
        switch(state)
            if(ROUND_ENDING)
                Depart()
            if(ROUND_DEPARTURE)
                StartBreak()
            if(ROUND_BREAK)
                world.Reboot()
                return
    UpdateLobby()

/datum/game_round/proc/TimeToRestart()
    var/left = phase_end - world.time
    if(state < ROUND_DEPARTURE)
        left += DEPARTURE_LENGTH
    if(state < ROUND_BREAK)
        left += BREAK_LENGTH
    return left

/datum/game_round/proc/Depart()
    state = ROUND_DEPARTURE
    phase_end = world.time + DEPARTURE_LENGTH
    for(var/client/viewer)
        viewer.LeaveRound()
    // Bodies of players who are not connected.
    for(var/mob/player/body in world)
        del(body)

/datum/game_round/proc/StartBreak()
    state = ROUND_BREAK
    phase_end = world.time + BREAK_LENGTH
    Tell("The next round begins in [DurationText(BREAK_LENGTH)]. Until then you can change your character: Character Creator, in the tab Account.")

// Out of the game and in front of the movie, but still connected.
/client/proc/LeaveRound()
    StopMusic()
    if(!istype(mob, /mob/player))
        // Already in the lobby. The creator would cover the movie.
        LeaveCreator()
        ShowTitleScreen()
        return
    var/mob/player/body = mob
    CloseContextMenu()
    StopVision()
    EndCombatView()
    is_typing = 0
    is_turning = 0
    // Off the map first, so nobody reads that the body stares into space.
    body.is_ghosting = 0
    body.loc = null
    mob = new /mob/lobby
    del(body)
    ApplyFilmGrain()
    // Admin tools need a body. The next round switches them on again.
    UpdateServerVerbs()
    if(admin_rank)
        admin_rank = RANK_NONE
        is_admin = 0
        players_window_open = 0
        CloseWindow("admin_players")
        CloseWindow("admin_log")
        UpdateAdminVerbs()
    RefreshPanel()

// The page of the movie has loaded: start it together with its music. Whoever
// connects late comes in at the right moment, or finds the screen already black.
/client/proc/StartDeparture()
    var/seconds = DEPARTURE_LENGTH / 10
    if(game_round.state == ROUND_DEPARTURE)
        seconds -= max(0, game_round.phase_end - world.time) / 10
        // Nobody misses the beginning because the page took a moment.
        if(seconds < 8)
            seconds = 0
        PlayMusic('isolation_departure.ogg', seconds)
    src << output("[seconds]", "titlebrowser:startMovie")

// ---- Music

/client
    // Goes up with every change, so older loops and fades know to stop.
    var/tmp/music_number = 0
    var/tmp/music_volume = 0

/client/proc/PlayMusic(music, start_second = 0, volume = MUSIC_VOLUME)
    music_number++
    music_volume = volume
    var/sound/piece = sound(music, 0, 0, MUSIC_CHANNEL, volume)
    piece.offset = start_second
    src << piece

/client/proc/StopMusic()
    music_number++
    src << sound(null, 0, 0, MUSIC_CHANNEL)

// The music of the title screen fades away when its player joins.
/client/proc/FadeTitleMusic()
    var/number = ++music_number
    spawn(0)
        for(var/part in 19 to 1 step -1)
            var/sound/change = sound(null, 0, 0, MUSIC_CHANNEL, music_volume * part / 20)
            change.status = SOUND_UPDATE
            src << change
            sleep(1.6)
            if(music_number != number)
                return
        StopMusic()

// metheme.ogg belongs to the introduction. After a pause meuniverse.ogg
// takes over, and comes back after each pause until the player joins. Asks the
// player's computer when a piece is over, so each can be exchanged for one of
// any length.
/client/proc/PlayTitleMusic()
    if(skip_intro)
        PlayMusic('meuniverse.ogg')
    else
        PlayMusic('metheme.ogg', 0, INTRO_MUSIC_VOLUME)
        StartIntro()
    var/number = music_number
    spawn(0)
        while(1)
            // Time to arrive and begin.
            sleep(100)
            while(music_number == number && MusicIsPlaying())
                sleep(10)
            if(music_number != number)
                return
            sleep(TITLE_MUSIC_PAUSE)
            if(music_number != number)
                return
            PlayMusic('meuniverse.ogg')
            number = music_number

// The introduction in TitleScreen.html follows its song. As soon as the player's
// computer plays it, the page hears which second it is at.
/client/proc/StartIntro()
    var/number = music_number
    spawn(0)
        for(var/attempt in 1 to 80)
            for(var/sound/piece in SoundQuery())
                if(piece.channel == MUSIC_CHANNEL && piece.offset > 0 && music_number == number)
                    src << output("[piece.offset]", "titlebrowser:startIntro")
                    return
            sleep(1)
            if(music_number != number)
                return

/client/proc/MusicIsPlaying()
    for(var/sound/piece in SoundQuery())
        if(piece.channel == MUSIC_CHANNEL)
            return 1
    return 0

// ---- Vote

/datum/game_round/proc/StartVote()
    vote_end = world.time + VOTE_LENGTH
    votes = list()
    for(var/client/voter)
        if(!istype(voter.mob, /mob/player))
            continue
        var/link = "byond://?src=\ref[voter];round_vote="
        voter.ChatLine("<div class='announcement'><b>ROUND</b><br>The round ends in [DurationText(end_time - world.time)]. Play for another [DurationText(ROUND_EXTENSION)]?<br><a href='[link]extend'>Extend</a> &nbsp; <a href='[link]end'>End on time</a></div>")

/datum/game_round/proc/Vote(client/voter, choice)
    if(!istype(voter.mob, /mob/player) || !(choice in list("extend", "end")))
        return
    if(!vote_end)
        voter.ChatLine("There is no vote at the moment.")
        return
    votes[voter.ckey] = choice
    voter.ChatLine(choice == "extend" ? "You voted to extend the round." : "You voted to end the round on time.")

// The round only goes on if more players want that than not.
/datum/game_round/proc/CountVotes()
    var/extend = 0
    var/end = 0
    for(var/voter in votes)
        if(votes[voter] == "extend")
            extend++
        else
            end++
    if(extend > end)
        SetEnd(end_time + ROUND_EXTENSION)
        Tell("The vote is over, [extend] to [end]: the round goes on. It now ends in [DurationText(end_time - world.time)].")
        return
    vote_end = 0
    vote_done = 1
    votes = null
    Tell("The vote is over, [extend] to [end]: the round ends in [DurationText(end_time - world.time)].")

// ---- Texts

/datum/game_round/proc/Tell(message)
    for(var/client/reader)
        reader.ChatLine("<div class='announcement'><b>[is_persistent ? uppertext(MODE_TITLE) : "ROUND"]</b><br>[message]</div>")

/proc/DurationText(duration)
    var/minutes = max(1, round(duration / 600, 1))
    var/hours = round(minutes / 60)
    minutes -= hours * 60
    var/list/parts = list()
    if(hours)
        parts += hours == 1 ? "1 hour" : "[hours] hours"
    if(minutes)
        parts += minutes == 1 ? "1 minute" : "[minutes] minutes"
    return jointext(parts, " and ")

/mob/player/verb/RoundTime()
    set name = "Round Time"
    set category = "Round"
    if(game_round.state == ROUND_ENDING)
        ChatLine("The round is over. The ship departs in [DurationText(game_round.phase_end - world.time)].")
    else if(!game_round.end_time)
        ChatLine("This round has no time limit.")
    else
        ChatLine("The round ends in [DurationText(game_round.end_time - world.time)].")

// ---- Admin tools, switched on in Admin.dm

/client/proc/ExtendRound()
    set name = "Extend Round"
    set category = "Admin"
    if(!HasPower(RANK_ADMIN))
        return
    var/choice = AskChoice("How long should the round go on?", "Extend Round", list("1 more hour", "3 more hours", "Endless"))
    if(!choice || !HasPower(RANK_ADMIN) || game_round.state != ROUND_RUNNING)
        return
    LogAdmin("extended the round: [lowertext(choice)]")
    if(choice == "Endless")
        game_round.SetEnd(0)
        game_round.Tell("This round no longer has a time limit.")
        return
    // An endless round gets its time limit back, counted from now.
    game_round.SetEnd(max(game_round.end_time, world.time) + (choice == "1 more hour" ? 36000 : 108000))
    game_round.Tell("The round now ends in [DurationText(game_round.end_time - world.time)].")

/client/proc/EndRound()
    set name = "End Round"
    set category = "Admin"
    if(!HasPower(RANK_ADMIN))
        return
    if(AskButtons("End this round for everyone? The ship departs after [DurationText(ENDING_LENGTH)], and the next round begins after [DurationText(ENDING_LENGTH + DEPARTURE_LENGTH + BREAK_LENGTH)].", "End Round", list("End round", "Cancel")) != "End round")
        return
    if(!HasPower(RANK_ADMIN) || game_round.state != ROUND_RUNNING)
        return
    LogAdmin("ended the round")
    game_round.End()
