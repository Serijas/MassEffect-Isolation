// Saves Universes and brings them back. Included by PersistentWorld.dm. In the
// code, a saved Universe is called "world".
//
// There is room for ten. The players vote on which one opens, or an admin locks
// one in the window "Server Mode". Players can export one as a file, and admins
// can import such a file into an empty place, see WorldShare.dm.
//
// The open world is saved every few minutes, when it ends and when the server
// shuts down. Rounds never read or write any of this.
//
// What is in a file: name, date and time (year, day, time),  every tile that is not as on the map, every
// object, and where each character stood. Only differences from the map are kept
// for tiles, so changes to TestMap.dmm still show up in a saved world.
//
// TO ADD SOMETHING NEW, for example items: give its type SavedVars(), a list of
// the names of its variables that matter (numbers, texts and plain lists):
//
//   /obj/item/id_card/SavedVars()
//       return ..() + list("owner_name", "access")
//
// Its place, and everything inside it that has SavedVars() too, is saved without
// further code, also inside a character. If something must happen after loading,
// such as showing the right picture, put it into Restored().
#include "WorldNames.dm"

#define MAX_WORLD_NAME 30
// Tenths of a real second between two saves.
#define WORLD_SAVE_PAUSE 3000
// The numbers of the one played last and of the one an admin has locked.
#define ACTIVE_WORLD_FILE "data/world/last_played.txt"
#define LOCKED_WORLD_FILE "data/world/locked.txt"
#define WORLD_FORMAT "ME5 Universe"

// What comes after the number in a file name, for example world_3_backup.json.
#define SAVE_NOW ""
// Only exists while a save is being written.
#define SAVE_NEW "_new"
// The save before the last one.
#define SAVE_BACKUP "_backup"
#define SAVE_FLUSHED "_flushed"
#define SAVE_DAMAGED "_damaged"

var/global/datum/world_save/world_save = new

/datum/world_save
    // The world that is open, or 0, and its name.
    var/slot = 0
    var/name = ""
    // The last save is done, or this world was flushed.
    var/is_closed = 0
    var/next_save = 0
    // No vote on which one opens. The other is for the next start only.
    var/locked_slot = 0
    var/next_slot = 0
    // For each of the ten: list(name, day, clock, date) or null if it is empty.
    // The day and clock are those in the world, the date is when it was played.
    var/list/worlds
    // The map as it was before anything changed. Tile types by position, names of
    // all things, and the things themselves with their names.
    var/list/map_tiles = list()
    var/list/map_names = list()
    var/list/map_things = list()
    // Characters who are not in the world: name from CharacterId() = record.
    var/list/people = list()

// ---- One thing

// The variables to save, or null if this is not saved at all.
/atom/movable/proc/SavedVars()
    return null

/atom/movable/proc/Restored()
    return

/obj/SavedVars()
    return list("dir")

// Lights, parts of doors and other things that belong to something else.
/obj/effect/SavedVars()
    return null

/obj/context_menu/SavedVars()
    return null

/obj/vision_plane/SavedVars()
    return null

/obj/vignette/SavedVars()
    return null

/obj/door/SavedVars()
    return ..() + list("is_open", "is_locked", "is_in_maintenance", "is_alarmed", "is_broken", "closes_by_itself")

/obj/door/Restored()
    // A door that was just made fits itself into the wall first.
    spawn(1)
        if(is_open)
            SetBodies("open")
            SetSolid(0)
            SetOpaque(0)
            if(!is_broken)
                PlanToClose()
                SealShut()
        RefreshLight()

/mob/player/SavedVars()
    return list("dir", "shuffle_x", "shuffle_y", "credits", "was_dressed", "body_max", "body_health", "body_excess", "maimed_parts", "wounded_parts", "bleeding_parts", "lost_parts", "stress", "life_state")

/mob/player/Restored()
    FindWornGear()
    RestoreBody()
    ShowOffset()

/atom/movable/proc/SaveRecord()
    var/list/names = SavedVars()
    if(!names)
        return null
    var/list/values = list()
    for(var/variable in names)
        values[variable] = vars[variable]
    var/list/inside = list()
    for(var/atom/movable/thing in contents)
        var/list/record = thing.SaveRecord()
        if(record)
            inside[++inside.len] = record
    return list("type" = "[type]", "x" = x, "y" = y, "z" = z, "values" = values, "inside" = inside)

/atom/movable/proc/LoadRecord(list/record)
    var/list/values = record["values"]
    for(var/variable in SavedVars())
        // Older saves do not know newer variables.
        // A number stays a number, whatever a changed file says.
        if((variable in values) && !(isnum(vars[variable]) && !isnum(values[variable])))
            vars[variable] = values[variable]
    // What it holds when it is new is replaced by what it held.
    for(var/atom/movable/thing in contents)
        if(thing.SavedVars())
            del(thing)
    for(var/list/inner in record["inside"])
        MakeFromRecord(inner, src)
    Restored()

// Things in older saves that have another type today: the guns from before there were models,
// and the chest rig, which is an outfit now.
/proc/TypeToday(path)
    var/static/list/renamed = list(
        /obj/item/weapon/pistol = /obj/item/weapon/pistol/predator,
        /obj/item/weapon/rifle = /obj/item/weapon/rifle/avenger,
        /obj/item/weapon/shotgun = /obj/item/weapon/shotgun/katana)
    // Takes a type or its name: a type that is gone from the code only has a name left.
    if("[path]" == "/obj/item/bag/rig")
        return text2path("/obj/item/bag/outfit/work_overalls")
    if(istext(path))
        path = text2path(path)
    return renamed[path] || path

// Returns null if the type no longer exists in the code.
/proc/MakeFromRecord(list/record, atom/place)
    var/path = TypeToday(record["type"])
    if(!ispath(path, /atom/movable) || !place)
        return null
    var/atom/movable/thing = new path(place)
    thing.LoadRecord(record)
    return thing

/proc/RecordedPlace(list/record)
    return locate(record["x"], record["y"], record["z"])

// ---- The map without any changes

// Runs once at the start, when every door has found its place.
/datum/world_save/proc/RememberMap()
    for(var/turf/tile in world)
        map_tiles["[tile.x],[tile.y],[tile.z]"] = tile.type
    for(var/atom/movable/thing in world)
        if(!IsLoose(thing))
            continue
        var/thing_name = "[thing.type] [thing.x],[thing.y],[thing.z]"
        // Two of the same kind on one tile.
        while(thing_name in map_names)
            thing_name += "+"
        map_names += thing_name
        map_things[thing] = thing_name

// Lies or stands on a tile and is saved, but is not a player.
/datum/world_save/proc/IsLoose(atom/movable/thing)
    return isturf(thing.loc) && !istype(thing, /mob/player) && thing.SavedVars()

// ---- Characters

/datum/world_save/proc/CharacterId(player_ckey, character_name)
    return "[player_ckey]/[ckey(character_name)]"

/datum/world_save/proc/PlayerRecord(mob/player/body)
    var/list/record = body.SaveRecord()
    var/turf/place = body.loc
    // Ghosts can be inside a wall.
    if(body.is_ghosting && !SpawnIsFree(place) && body.ghost_origin)
        place = body.ghost_origin
    if(isturf(place))
        record["x"] = place.x
        record["y"] = place.y
        record["z"] = place.z
    record["race"] = body.race
    record["sex"] = body.sex
    record["chosen_body"] = body.chosen_body
    return record

// The player leaves, but the world remembers the character.
/datum/world_save/proc/KeepPlayer(mob/player/body)
    if(body.ckey)
        people[CharacterId(body.ckey, body.name)] = PlayerRecord(body)

/mob/player
    // Race and sex from the character creator. Admins can change the body later.
    var/tmp/chosen_body = ""

/datum/world_save/proc/PlayerPlace(client/player)
    var/list/record = people[CharacterId(player.ckey, player.character.name)]
    if(!record)
        return null
    var/turf/place = RecordedPlace(record)
    if(!place || SpawnIsFree(place))
        return place
    for(var/turf/tile in orange(1, place))
        if(SpawnIsFree(tile))
            return tile
    return null

/datum/world_save/proc/RestorePlayer(mob/player/body, player_ckey)
    var/id = CharacterId(player_ckey, body.name)
    var/list/record = people[id]
    if(!record)
        return
    people -= id
    body.LoadRecord(record)
    // The body an admin gave, unless the player has chosen a new one since.
    if(record["chosen_body"] == body.chosen_body)
        body.SetBody(record["race"], record["sex"])

// ---- The ten worlds

/proc/WorldFile(number, kind = SAVE_NOW)
    return "data/world/world_[number][kind].json"

/proc/CleanWorldName(raw)
    var/static/regex/control = regex(@"[\x00-\x1F]+", "g")
    return trimtext(copytext_char(trimtext(control.Replace("[raw]", " ")), 1, MAX_WORLD_NAME + 1))

// Names, days and dates of all worlds. Reads the files only when needed.
/datum/world_save/proc/Worlds()
    if(!worlds)
        worlds = new /list(MAX_WORLDS)
        for(var/number in 1 to MAX_WORLDS)
            NoteWorld(number)
    return worlds

/datum/world_save/proc/NoteWorld(number)
    var/list/data
    for(var/kind in list(SAVE_NOW, SAVE_NEW, SAVE_BACKUP))
        data = ReadFile(WorldFile(number, kind))
        if(data)
            break
    if(!data)
        worlds[number] = null
        return
    worlds[number] = list("name" = data["name"], "day" = DateText(data), "clock" = ClockText(data), "date" = data["date"])

// The one that opens next: an admin's choice, the lock, the votes, or the last one.
/datum/world_save/proc/NextSlot()
    var/list/all = Worlds()
    if(next_slot && all[next_slot])
        return next_slot
    if(LockedSlot())
        return locked_slot
    var/list/votes = WorldVotes()
    var/best = 0
    var/is_tie = 0
    for(var/number in 1 to MAX_WORLDS)
        if(!votes[number])
            continue
        if(!best || votes[number] > votes[best])
            best = number
            is_tie = 0
        else if(votes[number] == votes[best])
            is_tie = 1
    return best && !is_tie ? best : ActiveSlot()

/datum/world_save/proc/WorldVotes()
    var/list/votes = new /list(MAX_WORLDS)
    var/list/all = Worlds()
    for(var/number in 1 to MAX_WORLDS)
        votes[number] = 0
    for(var/mob/lobby/person in world)
        if(person.client && person.world_vote && all[person.world_vote])
            votes[person.world_vote]++
    return votes

// Played last. If that one is gone, the first that exists.
/datum/world_save/proc/ActiveSlot()
    var/list/all = Worlds()
    var/active = ReadNumber(ACTIVE_WORLD_FILE) || 1
    if(!all[active])
        for(var/number in 1 to MAX_WORLDS)
            if(all[number])
                return number
    return active

/datum/world_save/proc/ReadNumber(path)
    var/number = fexists(path) ? text2num(file2text(path)) : 0
    return IsSlot(number) ? number : 0

/datum/world_save/proc/WriteNumber(path, number)
    fdel(path)
    text2file("[number]", path)

/datum/world_save/proc/LoadLock()
    locked_slot = ReadNumber(LOCKED_WORLD_FILE)

/datum/world_save/proc/SetLock(number)
    locked_slot = number
    WriteNumber(LOCKED_WORLD_FILE, number)

// 0 if none is locked, or if the locked one does not exist.
/datum/world_save/proc/LockedSlot()
    var/list/all = Worlds()
    return locked_slot && (all[locked_slot] || locked_slot == slot) ? locked_slot : 0

/datum/world_save/proc/IsSlot(number)
    return isnum(number) && number == round(number) && number >= 1 && number <= MAX_WORLDS

// An empty world: everything as on the map, on the first day.
/datum/world_save/proc/Create(number, new_name)
    var/list/all = Worlds()
    if(all[number])
        return
    WriteFile(number, FirstMoment() + list("name" = new_name, "tiles" = list(), "known" = list(), "gone" = list(), "added" = list(), "people" = list()))

/datum/world_save/proc/Rename(number, new_name)
    if(number == slot)
        name = new_name
        Save()
        return
    for(var/kind in list(SAVE_NOW, SAVE_BACKUP))
        var/list/data = ReadFile(WorldFile(number, kind))
        if(data)
            data["name"] = new_name
            WriteFile(number, data, data["date"])
            return

// Empties a slot. The last save stays as a file, until another flush.
/datum/world_save/proc/Flush(number)
    if(number == slot)
        Save()
        is_closed = 1
    for(var/kind in list(SAVE_NOW, SAVE_NEW, SAVE_BACKUP))
        if(ReadFile(WorldFile(number, kind)))
            CopyFile(WorldFile(number, kind), WorldFile(number, SAVE_FLUSHED))
            break
    for(var/kind in list(SAVE_NOW, SAVE_NEW, SAVE_BACKUP))
        fdel(WorldFile(number, kind))
    Worlds()
    NoteWorld(number)
    if(number == locked_slot)
        SetLock(0)

/datum/world_save/proc/BringBack(number)
    var/list/all = Worlds()
    if(all[number] || !ReadFile(WorldFile(number, SAVE_FLUSHED)))
        return
    CopyFile(WorldFile(number, SAVE_FLUSHED), WorldFile(number))
    NoteWorld(number)

// ---- Saving

// Not fcopy(), which failed for files that were only just written.
/proc/CopyFile(from, target)
    fdel(target)
    return text2file(file2text(from), target)

/datum/world_save/proc/Save()
    if(!slot || is_closed)
        return
    next_save = world.time + WORLD_SAVE_PAUSE
    var/list/tiles = list()
    for(var/turf/tile in world)
        var/place = "[tile.x],[tile.y],[tile.z]"
        if(map_tiles[place] != tile.type)
            tiles[place] = "[tile.type]"
    // Things from the map by name, everything else as a plain list.
    var/list/known = list()
    var/list/added = list()
    for(var/atom/movable/thing in world)
        if(!IsLoose(thing))
            continue
        var/thing_name = map_things[thing]
        if(thing_name)
            known[thing_name] = thing.SaveRecord()
        else
            added[++added.len] = thing.SaveRecord()
    var/list/everyone = people.Copy()
    for(var/mob/player/body in world)
        if(body.ckey && isturf(body.loc))
            everyone[CharacterId(body.ckey, body.name)] = PlayerRecord(body)
    // Guests get another key next time.
    for(var/id in everyone.Copy())
        if(IsGuestAccount(id))
            everyone -= id
    // Things from the map that are gone, for example because someone took them.
    var/list/gone = map_names.Copy()
    for(var/thing_name in known)
        gone -= thing_name
    WriteFile(slot, GalacticMoment() + list("name" = name, "tiles" = tiles, "known" = known, "gone" = gone, "added" = added, "people" = everyone))

/datum/world_save/proc/WriteFile(number, list/data, date = time2text(world.realtime, "YYYY-MM-DD hh:mm"))
    data["date"] = date
    data["format"] = WORLD_FORMAT
    data["version"] = 1
    var/new_file = WorldFile(number, SAVE_NEW)
    fdel(new_file)
    text2file(json_encode(data), new_file)
    // At every moment, at least one complete file exists.
    if(!ReadFile(new_file))
        world.log << "The world [number] could not be saved."
        return
    if(ReadFile(WorldFile(number)))
        CopyFile(WorldFile(number), WorldFile(number, SAVE_BACKUP))
    else if(fexists(WorldFile(number)))
        CopyFile(WorldFile(number), WorldFile(number, SAVE_DAMAGED))
    if(CopyFile(new_file, WorldFile(number)))
        fdel(new_file)
    Worlds()
    NoteWorld(number)

// ---- Loading

// Returns the contents of a complete save, or null.
/datum/world_save/proc/ReadFile(path)
    return fexists(path) ? DecodeWorld(file2text(path)) : null

/datum/world_save/proc/DecodeWorld(text)
    var/list/data
    try
        data = json_decode(text)
    catch
        return null
    if(!istype(data, /list) || data["format"] != WORLD_FORMAT || data["version"] != 1)
        return null
    if(!istext(data["name"]) || !IsMoment(data))
        return null
    for(var/part in list("tiles", "known", "gone", "added", "people"))
        if(!istype(data[part], /list))
            return null
    return data

// Opens the next world. An empty place becomes a new one.
/datum/world_save/proc/Load()
    if(slot)
        return
    var/number = NextSlot()
    var/list/data
    for(var/kind in list(SAVE_NOW, SAVE_NEW, SAVE_BACKUP))
        var/path = WorldFile(number, kind)
        data = ReadFile(path)
        if(data)
            break
        if(fexists(path))
            world.log << "[path] could not be read. A copy is in [WorldFile(number, SAVE_DAMAGED)]."
            CopyFile(path, WorldFile(number, SAVE_DAMAGED))
    slot = number
    next_slot = 0
    WriteNumber(ACTIVE_WORLD_FILE, number)
    name = data ? data["name"] : "[UNIVERSE] [number]"
    if(data)
        Fill(data)
    // Also tells the list of worlds when it was played last.
    next_save = world.time + 50

/datum/world_save/proc/Fill(list/data)
    game_round.SetClock(data)
    people = data["people"]
    var/list/tiles = data["tiles"]
    for(var/position in tiles)
        var/list/numbers = splittext(position, ",")
        var/turf/tile = locate(text2num(numbers[1]), text2num(numbers[2]), text2num(numbers[3]))
        var/path = text2path(tiles[position])
        if(tile && ispath(path, /turf))
            new path(tile)
    var/list/known = data["known"]
    var/list/gone = data["gone"]
    for(var/atom/movable/thing in map_things.Copy())
        var/thing_name = map_things[thing]
        if(thing_name in gone)
            del(thing)
            continue
        // Without a record it is new on the map.
        var/list/record = known[thing_name]
        if(!record)
            continue
        var/turf/place = RecordedPlace(record)
        if(place && place != thing.loc)
            thing.loc = place
        thing.LoadRecord(record)
    for(var/list/record in data["added"])
        MakeFromRecord(record, RecordedPlace(record))

/world/Reboot(reason)
    world_save.Save()
    world_save.is_closed = 1
    game_round.RememberMenu()
    ..()

// The server shuts down.
/world/Del()
    if(world_save)
        world_save.Save()
    ..()
