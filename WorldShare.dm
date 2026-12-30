// Export a Universe as one file, and import such a file. Included by Login.dm.
//
// A file holds the world itself: name, clock, tiles and objects. Characters and
// everything about players stay out.
//
// An imported file comes from a stranger. So nothing is taken over as it is:
// CleanWorld() builds a new list and only copies what it knows, and only then
// is it written into an empty place.
#include "WorldNames.dm"
#include "WorldSave.dm"

#define WORLD_FILE_ENDING ".universe.json"
// Letters in the file, and brackets as a measure of how complicated it is.
#define MAX_IMPORT_SIZE 2000000
#define MAX_IMPORT_BRACKETS 200000
#define MAX_IMPORT_DEPTH 40
#define MAX_IMPORT_THINGS 5000
#define MAX_IMPORT_TEXT 2000
#define MAX_IMPORT_YEAR 9999
// Tenths of a second between two exports by the same player.
#define EXPORT_PAUSE 100

/client
    var/tmp/next_export = 0
    // The player was just asked for a file.
    var/tmp/awaits_import = 0

// ---- Export

/client/verb/ExportWorld()
    set name = "Export " + UNIVERSE
    set category = UNIVERSE
    var/list/all = world_save.Worlds()
    var/list/choices = list()
    for(var/number in 1 to MAX_WORLDS)
        var/list/entry = all[number]
        if(entry)
            choices["[number]. [entry["name"]]"] = number
    if(!choices.len)
        ChatLine("There is no [UNIVERSE] to export yet.")
        return
    var/chosen = choices[1]
    if(choices.len > 1)
        chosen = AskChoice("Which one would you like to save as a file? It holds the places, doors and clock, but no characters.", "Export [UNIVERSE]", choices)
        if(!chosen)
            return
    if(world.time < next_export)
        ChatLine("Please wait a few seconds before the next export.")
        return
    next_export = world.time + EXPORT_PAUSE
    var/number = choices[chosen]
    // With the newest changes, if it is the open one.
    if(number == world_save.slot)
        world_save.Save()
    var/list/data = world_save.ReadFile(WorldFile(number))
    if(!data)
        ChatLine("This [UNIVERSE] could not be read.")
        return
    data["people"] = list()
    data -= "date"
    var/path = "data/world/export_[ckey].json"
    fdel(path)
    text2file(json_encode(data), path)
    var/static/regex/unsafe = regex(@"[^A-Za-z0-9 _-]+", "g")
    var/file_name = trimtext(unsafe.Replace(data["name"], "_")) || UNIVERSE
    src << ftp(file(path), "[file_name][WORLD_FILE_ENDING]")

// ---- Import

// Nothing else in the game asks players for a file.
/client/AllowUpload(filename, filelength)
    if(!awaits_import || !MaySetMode())
        return 0
    if(filelength > MAX_IMPORT_SIZE)
        spawn(0)
            AskButtons("This file is too large to be a [UNIVERSE].", "Import")
        return 0
    return 1

/client/proc/ImportWorld(number)
    var/list/all = world_save.Worlds()
    if(all[number] || number == world_save.slot || awaits_import)
        return 0
    awaits_import = 1
    var/chosen = input(src, "Choose a file that ends with [WORLD_FILE_ENDING]", "Import [UNIVERSE]") as null|file
    awaits_import = 0
    if(!chosen || !MaySetMode())
        return 0
    var/list/data = length(chosen) <= MAX_IMPORT_SIZE ? CleanWorld(file2text(chosen)) : null
    if(!data)
        AskButtons("This file is not a [UNIVERSE], or it is damaged. Nothing was changed.", "Import")
        return 0
    all = world_save.Worlds()
    if(all[number] || number == world_save.slot || !MaySetMode())
        return 0
    world_save.WriteFile(number, data)
    LogAdmin("imported the [UNIVERSE] [number], [data["name"]]")
    return 1

// Returns a safe copy of what is in the file, or null if it cannot be used.
/proc/CleanWorld(text)
    if(!istext(text) || !IsSimpleJson(text))
        return null
    var/list/data = world_save.DecodeWorld(text)
    if(!data)
        return null
    var/world_name = CleanWorldName(data["name"])
    if(!length(world_name) || data["year"] > MAX_IMPORT_YEAR)
        return null
    var/list/tiles = list()
    for(var/position in data["tiles"])
        var/list/raw_tiles = data["tiles"]
        var/list/numbers = istext(position) && length(position) < 20 ? splittext(position, ",") : list()
        if(numbers.len != 3 || tiles.len >= world.maxx * world.maxy * world.maxz)
            return null
        for(var/i in 1 to 3)
            numbers[i] = text2num(numbers[i])
            if(!IsWhole(numbers[i], 1, 1000))
                return null
        var/path = istext(raw_tiles[position]) ? text2path(raw_tiles[position]) : null
        if(ispath(path, /turf))
            tiles[jointext(numbers, ",")] = "[path]"
    // Counts all things in the file, also those inside others.
    var/list/counter = list(0)
    var/list/known = list()
    var/list/raw_known = data["known"]
    for(var/thing_name in raw_known)
        if(!istext(thing_name) || length(thing_name) > 200)
            return null
        var/list/record = CleanRecord(raw_known[thing_name], counter)
        if(record)
            known[thing_name] = record
    var/list/gone = list()
    for(var/thing_name in data["gone"])
        if(!istext(thing_name) || length(thing_name) > 200 || gone.len >= MAX_IMPORT_THINGS)
            return null
        gone += thing_name
    var/list/added = list()
    for(var/raw_record in data["added"])
        var/list/record = CleanRecord(raw_record, counter)
        if(record)
            added[++added.len] = record
    if(counter[1] > MAX_IMPORT_THINGS)
        return null
    return list("name" = world_name, "year" = data["year"], "day" = data["day"], "time" = data["time"], "tiles" = tiles, "known" = known, "gone" = gone, "added" = added, "people" = list())

// Things of a kind this game does not have, or that nobody may bring in, are left out.
/proc/CleanRecord(list/raw, list/counter, depth = 0)
    if(!istype(raw, /list) || depth > 6 || ++counter[1] > MAX_IMPORT_THINGS)
        return null
    var/path = istext(raw["type"]) ? TypeToday(raw["type"]) : null
    if(!ispath(path, /obj) || ispath(path, /obj/effect) || ispath(path, /obj/context_menu) || ispath(path, /obj/vision_plane) || ispath(path, /obj/vignette))
        return null
    var/list/record = list("type" = "[path]")
    for(var/axis in list("x", "y", "z"))
        var/number = raw[axis]
        record[axis] = isnum(number) && number >= 0 && number <= 1000 ? round(number) : 0
    var/list/values = list()
    var/list/raw_values = raw["values"]
    if(istype(raw_values, /list))
        for(var/variable in raw_values)
            // LoadRecord() only uses the names from SavedVars().
            if(istext(variable) && length(variable) <= 50 && values.len < 100)
                values[variable] = CleanValue(raw_values[variable])
    record["values"] = values
    var/list/inside = list()
    if(istype(raw["inside"], /list))
        for(var/raw_inner in raw["inside"])
            var/list/inner = CleanRecord(raw_inner, counter, depth + 1)
            if(inner)
                inside[++inside.len] = inner
    record["inside"] = inside
    return record

// Only plain numbers, texts and short lists of them.
/proc/CleanValue(raw, depth = 0)
    if(isnum(raw))
        return raw >= -1000000 && raw <= 1000000 ? raw : 0
    if(istext(raw))
        var/static/regex/control = regex(@"[\x00-\x09\x0B-\x1F]+", "g")
        return copytext_char(control.Replace(raw, " "), 1, MAX_IMPORT_TEXT + 1)
    if(!istype(raw, /list) || depth >= 4)
        return null
    var/list/raw_list = raw
    var/list/result = list()
    for(var/i in 1 to min(raw_list.len, 200))
        var/entry = raw_list[i]
        var/value = istext(entry) ? raw_list[entry] : null
        entry = CleanValue(entry, depth + 1)
        if(isnull(value))
            result[++result.len] = entry
        else
            result[entry] = CleanValue(value, depth + 1)
    return result

// Looks at the brackets first, because extremely nested files can hurt the server.
/proc/IsSimpleJson(text)
    if(length(text) > MAX_IMPORT_SIZE)
        return 0
    var/static/regex/bracket = regex(@"[\[\]{}]")
    var/depth = 0
    var/count = 0
    var/place = 1
    while(bracket.Find(text, place))
        place = bracket.index + 1
        depth += (bracket.match in list("{", "\[")) ? 1 : -1
        if(++count > MAX_IMPORT_BRACKETS || depth > MAX_IMPORT_DEPTH)
            return 0
    return count > 0
