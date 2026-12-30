// Joining and leaving. The character comes from the window in Character.dm.
// Admin rights come from the BYOND key.
#include "Admin.dm"
#include "Round.dm"
#include "PersistentWorld.dm"
#include "WorldShare.dm"
#include "Character.dm"

// BYOND names visitors without an account "Guest-" plus a number.
/proc/IsGuestAccount(player_key)
    return findtext(player_key, "Guest-") == 1

/proc/ValidPlayerName(username)
    var/static/regex/allowed = regex(@"^[A-Za-z0-9][A-Za-z0-9 _-]{0,23}$")
    return istext(username) && allowed.Find(username) && !findtext(username, "  ")

/proc/AvailableSpawn()
    var/obj/spawnpoint/marker = locate(/obj/spawnpoint)
    if(!marker)
        return null
    if(isturf(marker.loc) && SpawnIsFree(marker.loc))
        return marker.loc
    for(var/turf/floor/tile in range(1, marker))
        if(SpawnIsFree(tile))
            return tile

/proc/SpawnIsFree(turf/tile)
    if(!tile || tile.density)
        return 0
    for(var/atom/movable/obstacle in tile)
        if(obstacle.density)
            return 0
    return 1

/mob/lobby
    density = 0
    invisibility = 101
    // Waiting for the round to begin, with a finished character.
    var/tmp/is_ready = 0

/mob/lobby/Login()
    // Stay off the map and expose no player verbs until sign-in succeeds.
    ..()
    client.ApplyTextPreferences()
    client.LoadWindows()
    client.ApplyWindowFrame()
    loc = null
    client.ShowTitleScreen()

// ---- Title screen: fills the game window until the player has a body.
// The page is TitleScreen.html, its pictures come from Tools\DrawTitleScreen.ps1.

/client
    var/tmp/title_shown = 0
    var/tmp/title_ready = 0

/client/proc/ShowTitleScreen()
    title_shown = 1
    title_ready = 0
    PlaceGearPanel()
    may_set_mode = MaySetMode()
    UpdateServerVerbs()
    CheckReturning()
    // After a round, the movie takes the place of the title screen.
    if(game_round.state >= ROUND_DEPARTURE)
        src << browse(WidePage(ThemedPage(WithSlots(file2text('DepartureMovie.html')))), "window=titlebrowser")
        winset(src, "mainwindow.mainvsplit", "left=titlewindow")
        return
    var/page = ThemedPage(WithSlots(file2text('TitleScreen.html')))
    var/list/pictures = list("__SPACE__" = 'TitleSpace.png', "__LOGO__" = 'TitleLogo.png', "__LOGOWORD__" = 'TitleWord.png', "__LOGONAME__" = 'TitleName.png', "__SHIP1__" = 'TitleShip1.png', "__SHIP2__" = 'TitleShip2.png')
    for(var/place in pictures)
        // The name changes with the picture, so nobody sees an old one.
        var/file_name = "title_[copytext(md5(pictures[place]), 1, 9)].png"
        src << browse_rsc(pictures[place], file_name)
        page = replacetext(page, place, file_name)
    page = replacetext(page, "__INTRO__", skip_intro ? "\"\"" : ScriptText("IntroText.txt", 'IntroText.txt'))
    page = replacetext(page, "__ROUND_LENGTH__", DurationText(ROUND_LENGTH))
    page = replacetext(page, "__MODE_TITLE__", MODE_TITLE)
    page = replacetext(page, "__LINES__", ScriptText("TitleLines.txt", 'TitleLines.txt'))
    src << browse(WidePage(page), "window=titlebrowser")
    winset(src, "mainwindow.mainvsplit", "left=titlewindow")

// A text file, ready for the page's script. The file next to the game wins over
// the compiled one, so a new text only needs a new connection, not a compile.
/proc/ScriptText(path, compiled)
    var/text = fexists(path) ? file2text(path) : file2text(compiled)
    // No text can end the script early.
    return replacetext(json_encode("[text]"), "<", "\\u003c")

/client/proc/HideTitleScreen()
    winset(src, "mainwindow.mainvsplit", "left=mapwindow")
    if(!title_shown)
        ShowGearPanel()
        return
    title_shown = 0
    title_ready = 0
    ShowGearPanel()
    FadeTitleMusic()
    // An empty page, so nothing keeps moving out of sight.
    src << browse("<html><body style='background:#020308'></body></html>", "window=titlebrowser")
    winset(src, "mapwindow.map", "focus=true")

// The only way to the characters and their creator, in the panel at the top right.
/mob/lobby/verb/OpenCreator()
    set name = "Character Creator"
    set category = "Account"
    if(client)
        client.ToggleSlots()

// Counts characters in the game and those waiting for the round to begin.
/proc/NameInUse(username, client/except)
    for(var/mob/player/other in world)
        if(ckey(other.name) == ckey(username) && !other.IsDead())
            return 1
    for(var/client/other)
        var/mob/lobby/lobby = other.mob
        if(other != except && istype(lobby) && lobby.is_ready && ckey(other.character.name) == ckey(username))
            return 1
    return 0

/mob/lobby/Logout()
    ..()
    del(src)

// The body stays in the world when its player disconnects. BYOND leaves the key
// on it, so reconnecting in the same round returns the player to this body.
/mob/player/Logout()
    is_running = 0
    trigger_held = 0
    is_disconnected = 1
    disconnect_time = world.time
    StopGhosting()
    StopStaggering()
    ..()
    if(loc)
        ShowToWatchers(FormatChatAction("stares blankly into space."), src)
