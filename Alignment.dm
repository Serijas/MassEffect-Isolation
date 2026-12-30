// Paragon and Renegade: one level for each character, kept between rounds. It is a tug
// of war from -100, all Paragon, over 0 to 100, all Renegade. Included by Character.dm.
// Which backgrounds ask for a level: BackgroundNeeds() in CharacterTexts.dm.
// Nothing in the game changes the level yet, only the admin tool below.

#define MAX_ALIGNMENT 100

/proc/CleanAlignment(value)
    return isnum(value) ? clamp(round(value, 1), -MAX_ALIGNMENT, MAX_ALIGNMENT) : 0

/proc/AlignmentText(value)
    if(!value)
        return "0"
    return "[abs(value)] [value < 0 ? "Paragon" : "Renegade"]"

// Returns why a character with this level cannot have the background, or null.
/proc/BackgroundProblem(background, alignment)
    var/list/needs = BackgroundNeeds()
    var/list/need = needs[background]
    if(!need)
        return null
    // The same for both sides.
    if(need["Paragon"] == need["Renegade"])
        if(abs(alignment) >= need["Paragon"])
            return null
        return "The background [background] needs [need["Paragon"]] of either Paragon or Renegade. Choose another one."
    var/list/sides = list()
    if(need["Paragon"])
        if(-alignment >= need["Paragon"])
            return null
        sides += "[need["Paragon"]] Paragon"
    if(need["Renegade"])
        if(alignment >= need["Renegade"])
            return null
        sides += "[need["Renegade"]] Renegade"
    return "The background [background] needs [jointext(sides, " or ")]. Choose another one."

// Everything that changes the level goes through here.
/client/proc/SetAlignment(value)
    if(!character)
        LoadCharacter()
    character.alignment = CleanAlignment(value)
    SaveCharacter()
    CallCreator("setAlignment", "[character.alignment]")
    // Nobody waits for the round with a background that is locked again.
    var/mob/lobby/lobby = mob
    if(istype(lobby) && lobby.is_ready && character.BackgroundMissing())
        lobby.is_ready = 0
        TellReady(0)
        game_round.LobbyChanged()

// ---- The tool for the host and full admins, also on the title screen

// Returns the client whose character is meant, or null. Also for Competency.dm.
/client/proc/AskWhoseCharacter(title)
    if(!MaySetMode())
        return null
    // Only ask if there is a choice.
    var/list/people = list()
    for(var/client/person)
        people[person.key] = person
    var/client/target = src
    if(people.len > 1)
        var/chosen_person = AskChoice("Whose character?", title, people, key)
        if(!chosen_person)
            return null
        target = people[chosen_person]
    if(target && !target.character)
        target.LoadCharacter()
    return target

/client/proc/SetParagonRenegade()
    set name = "Set Paragon or Renegade"
    set category = "Admin"
    var/client/target = AskWhoseCharacter("Paragon and Renegade")
    if(!target)
        return
    var/side = AskButtons("[target.key] has [AlignmentText(target.character.alignment)]. Which side?", "Paragon and Renegade", list("Paragon", "Renegade", "Cancel"))
    if(side == "Cancel")
        return
    var/level = AskNumber("How much [side], from 0 to [MAX_ALIGNMENT]?", "Paragon and Renegade")
    if(!isnum(level) || !target || !MaySetMode())
        return
    level = clamp(level, 0, MAX_ALIGNMENT)
    target.SetAlignment(side == "Paragon" ? -level : level)
    LogAdmin("set [target.key] to [AlignmentText(target.character.alignment)]")
