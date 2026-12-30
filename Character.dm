// The character creator: name, race, sex, description and name color.
// Included by Login.dm. It has two windows: CharacterWindow.html with the race and
// all texts, and beside it BodyWindow.html with the body, its sex, height, width and colors.
// Round.dm comes first, because this file uses its round states.
#include "Round.dm"
#include "WorldNames.dm"
#include "CharacterTexts.dm"
#include "Alignment.dm"
#include "SkillTrees.dm"
#include "Competency.dm"
#include "CharacterSlots.dm"

#define MAX_DESCRIPTION_LENGTH 1000
#define MAX_DESCRIPTION_LINES 15
// The window sends its answer in pieces, because one link cannot hold it all.
#define MAX_CREATOR_PIECES 120
// An unfinished description may be too long, but not endlessly.
#define MAX_DRAFT_LENGTH 5000

/datum/character
    var/name = ""
    var/race = "Human"
    var/sex = "Male"
    // Both have no effect in the game yet, see CharacterTexts.dm.
    var/combat_class = "Soldier"
    // "" until one is chosen. Each race has its own, see RaceBackgrounds().
    var/background = ""
    // From -100, all Paragon, to 100, all Renegade. Only changed by SetAlignment().
    var/alignment = 0
    // The skills of the chosen class, name = 1. See SkillTrees.dm, and Competency.dm for
    // everything that is bought.
    var/list/build = list()
    // Colors of the skin and of everything on it, see SkinTone.dm.
    var/list/looks = list()
    // From -HEIGHT_STEPS to HEIGHT_STEPS, see BodyHeight.dm.
    var/height = 0
    // From -WIDTH_STEPS to WIDTH_STEPS, see BodyWidth.dm.
    var/width = 0
    // "#RRGGBB", or null for the normal color of names.
    var/name_color
    // Plain text with [b], [i], [u] and [c=#RRGGBB] around the formatted parts.
    // What others see when they look at the character.
    var/description = ""
    // Whatever the player likes to share about it, in the same way.
    var/about = ""

// The races a player can choose. Bodies.dm knows more, for admins.
/proc/CreatorRaces()
    var/static/list/races = list("Human", "Asari", "Turian", "Krogan", "Salarian", "Quarian")
    return races

// Shown in grey below the others, because they are not made yet.
/proc/FutureRaces()
    var/static/list/races = list("Batarian", "Vorcha", "Volus", "Elcor", "Drell", "Hanar")
    return races

// The text about a race. A blank line starts a new paragraph.
/proc/RaceLore(race)
    var/static/list/lore = list(
        "Human" = "Homeworld: Earth\n\nHumanity is the newcomer of the galaxy. Prothean ruins on Mars opened the way to the stars in 2148, and less than ten years later the first meeting with another species, the turians, ended in the First Contact War.\n\nSince then the Systems Alliance has spread its colonies at a pace that worries older powers. Humans are seen as ambitious, adaptable and hard to predict. Some admire that. Others wish they would wait their turn.",
        "Asari" = "Homeworld: Thessia\n\nThe asari were the first living species to find the Citadel, and they helped to found its Council. They are known as diplomats, scholars and traders who prefer a patient answer to a quick one.\n\nAn asari can live for a thousand years, passing through the stages of maiden, matron and matriarch. All of them have a natural gift for biotics. They have a single gender and can have children with a partner of any species by joining their nervous systems.",
        "Turian" = "Homeworld: Palaven\n\nPalaven's sun is harsh, and turians carry a metallic plating that shields them from its radiation. Their food is built from different proteins than ours, so a human meal does them no good and may do harm.\n\nTurian society is a strict hierarchy of citizenship tiers. Everyone serves from the age of fifteen, as a soldier or in another public duty. They value discipline, honesty and responsibility, and their fleet keeps the peace in Citadel space.",
        "Krogan" = "Homeworld: Tuchanka\n\nTuchanka tries to kill everything that lives on it, and the krogan are what survived. They have thick hides, spare organs and lives that can last for more than a thousand years.\n\nThe salarians gave them spaceflight to win the Rachni Wars. When the krogan then kept expanding, the genophage was released against them. Only very few of their pregnancies succeed since then. Many krogan now live as mercenaries or bodyguards, far from their clans.",
        "Quarian" = "Homeworld: Rannoch, lost\n\nThe quarians built the geth to work for them. When the machines began to ask questions, their makers tried to shut them down and lost the war that followed. The survivors have lived aboard the Migrant Fleet for about three hundred years.\n\nTheir immune systems were never strong, and generations in clean ships have weakened them further, so quarians wear sealed suits almost everywhere. Like turians, they need food built from other proteins than ours. Young quarians leave the Fleet on their Pilgrimage and return with something of use to a new ship.",
        "Salarian" = "Homeworld: Sur'Kesh\n\nSalarians are warm-blooded amphibians who do everything fast: they think, speak and move quickly, and need only about an hour of sleep. They rarely live past forty.\n\nThat short life goes into science, invention and secrets. Salarian spies were a force in the galaxy before their fleets were. Their families are led by women, the dalatrasses, who seldom leave their worlds. Most salarians met elsewhere are male.")
    return lore[race]

// ---- Opening the window

/client
    var/tmp/datum/character/character
    var/tmp/creator_loaded = 0
    var/tmp/creator_body_loaded = 0
    var/tmp/creator_placed = 0
    // What the Outfitter and the Loadout offer. Once for each time the window opens.
    var/tmp/creator_goods_sent = 0
    // Race = list(sex, looks), for returning to a race while the window is open.
    var/tmp/list/creator_bodies = list()
    // The window is hidden already, but still hands over the last changes.
    var/tmp/creator_leaving = 0
    var/tmp/list/creator_pieces
    // What is wrong with the character, for the window that opens because of it.
    var/tmp/creator_problem
    var/tmp/is_finishing_creator = 0
    // When it closed, in world.time.
    var/tmp/creator_closed = -100

/client/proc/ShowCreator()
    if(!istype(mob, /mob/lobby))
        return
    TellCreatorOpen(1)
    // Still there: bring it back exactly as it was.
    if(creator_loaded)
        creator_leaving = 0
        winset(src, "character_body", "is-visible=true")
        winset(src, "character", "is-visible=true;focus=true")
        CallCreator("stay", "1")
        return
    if(!character)
        LoadCharacter()
    creator_leaving = 0
    creator_pieces = null
    var/list/pictures = BodyPictures()
    for(var/file_name in pictures)
        src << browse_rsc(pictures[file_name], file_name)
    OpenWindow(ThemedPage(file2text('CharacterWindow.html')), "character", "Character Creator", 1080, 820, "creator=leave")
    winset(src, "character", list("on-close" = ".creator-closed"))
    OpenWindow(ThemedPage(file2text('BodyWindow.html')), "character_body", "Body", 720, 820, "creator=leave", 1, 240)
    winset(src, "character_body", list("on-close" = ".creator-closed"))
    // On the same screen as the game. The page then finds the middle, because BYOND
    // does not know where a maximized window really is.
    var/game_place = winget(src, "mainwindow", "pos")
    winset(src, null, list("character.pos" = game_place, "character_body.pos" = game_place))

// The pages of the main window report the next click, which closes the creator.
/client/proc/TellCreatorOpen(is_open)
    var/list/pages = list()
    if(title_ready)
        pages += "titlebrowser"
    if(panel_ready)
        pages += "panelbrowser"
    if(chat_ready)
        pages += "chatbrowser"
    for(var/page in pages)
        src << output("[is_open]", "[page]:setCreatorOpen")

// Hide the windows at once, then let the page send what changed last.
/client/proc/LeaveCreator()
    TellCreatorOpen(0)
    if(!creator_loaded)
        CloseCreator()
        return
    if(creator_leaving)
        return
    var/leave_time = world.time
    creator_leaving = leave_time
    winset(src, "character", "is-visible=false")
    winset(src, "character_body", "is-visible=false")
    CallCreator("leave", "1")
    spawn(50)
        // The page did not answer.
        if(creator_leaving == leave_time)
            CloseCreator()

// Alt+F4. The pages are gone at once, but have saved already.
/client/verb/CreatorClosed()
    set name = ".creator-closed"
    set hidden = 1
    CloseCreator()

// Closes the windows and waits for the last changes. Returns 1 when nothing of the
// creator is left, so the character can be used or exchanged for another one.
/client/proc/FinishCreator()
    if(is_finishing_creator)
        return 0
    if(creator_loaded)
        is_finishing_creator = 1
        LeaveCreator()
        while(creator_loaded && creator_leaving)
            sleep(1)
        is_finishing_creator = 0
    // Or the player opened it again meanwhile.
    return istype(mob, /mob/lobby) && !creator_loaded

/client/proc/CloseCreator()
    creator_loaded = 0
    creator_body_loaded = 0
    creator_placed = 0
    creator_goods_sent = 0
    creator_bodies = list()
    creator_leaving = 0
    creator_pieces = null
    creator_closed = world.time
    TellCreatorOpen(0)
    src << browse(null, "window=character")
    src << browse(null, "window=character_body")
    ForgetNewCharacter()

// The name of a picture contains a fingerprint of Bodies.dmi. After a change to
// the bodies, nobody sees an old picture that their computer still remembers.
/proc/BodyPictureName(state, direction)
    var/static/fingerprint = copytext(md5('Bodies.dmi'), 1, 9)
    return "body_[state]_[direction]_[fingerprint].png"

// File name = picture, for every body in the creator from all four sides.
/proc/BodyPictures()
    var/static/list/pictures
    if(!pictures)
        pictures = list()
        var/list/bodies = PlayableBodies()
        for(var/race in CreatorRaces())
            for(var/sex in bodies[race])
                for(var/part in list("skin") + BodyParts())
                    for(var/state in PartStates("[lowertext(race)]_[lowertext(sex)]", part))
                        for(var/direction in list(SOUTH, WEST, NORTH, EAST))
                            var/icon/picture = icon('Bodies.dmi', state, direction, 1, 0)
                            pictures[BodyPictureName(state, direction)] = fcopy_rsc(picture)
    return pictures

// Every part of a body that has a color of its own, for the page: its color
// table, and for each pattern four pictures and the color they are drawn in.
/proc/CreatorParts(race, sex)
    var/list/parts = list()
    for(var/part in list("skin") + BodyParts())
        var/list/patterns = list()
        for(var/state in PartStates("[lowertext(race)]_[lowertext(sex)]", part))
            var/list/sides = list()
            for(var/direction in list(SOUTH, WEST, NORTH, EAST))
                sides += BodyPictureName(state, direction)
            patterns[++patterns.len] = list("sides" = sides, "drawn" = DrawnTone(state))
        if(patterns.len)
            parts[++parts.len] = list("name" = part, "optional" = IsOptionalPart(part), "table" = ToneTable(race, part), "patterns" = patterns)
    return parts

// The page has loaded and can now be filled.
/client/proc/FillCreator()
    creator_loaded = 1
    CountCredits()
    var/list/races = list()
    var/list/all_backgrounds = RaceBackgrounds()
    // Background = the name of its outfit.
    var/list/outfits = list()
    for(var/race in CreatorRaces())
        var/list/backgrounds = list()
        for(var/background in all_backgrounds[race])
            backgrounds += background
            var/obj/item/outfit = BackgroundOutfit(background)
            outfits[background] = outfit ? initial(outfit.name) : ""
        races[++races.len] = list("name" = race, "lore" = RaceLore(race), "backgrounds" = backgrounds, "attributes" = RaceAttributes(race))
    var/mob/lobby/lobby = mob
    var/list/data = list(
        "races" = races,
        "future_races" = FutureRaces(),
        "name" = character.name,
        "race" = character.race,
        "classes" = ClassTexts(),
        "combat_class" = character.combat_class,
        "backgrounds" = BackgroundTexts(),
        "background" = character.background,
        "outfits" = outfits,
        "loadout_cost" = list("competency" = character.LoadoutCompetency(), "credits" = character.LoadoutCredits()),
        "background_is_missing" = creator_problem && character.BackgroundMissing() ? 1 : 0,
        "needs" = BackgroundNeeds(),
        "alignment" = character.alignment,
        "trees" = SkillTrees(),
        "skill_costs" = SkillCosts(),
        "class_points" = CLASS_POINTS,
        "max_extra_points" = MAX_EXTRA_POINTS,
        "point_price" = SKILL_POINT_PRICE,
        "extra_points" = character.extra_points,
        "learned" = character.learned,
        "attribute_texts" = AttributeTexts(),
        "max_attribute" = MAX_ATTRIBUTE,
        "attribute_price" = ATTRIBUTE_PRICE,
        "credit_offers" = CreditOffers(),
        "credits" = CreditsBefore(),
        "competency" = character.competency,
        "wishes" = character.Wishes(),
        "message" = creator_problem,
        // The page then points to the field for the name.
        "name_is_wrong" = creator_problem && NameProblem(character.name) ? 1 : 0,
        "name_color" = character.name_color,
        "description" = character.description,
        "about" = character.about,
        "max_length" = MAX_DESCRIPTION_LENGTH,
        "max_lines" = MAX_DESCRIPTION_LINES,
        "is_ready" = istype(lobby) && lobby.is_ready)
    creator_problem = null
    CallCreator("setCreator", json_encode(data))
    PlaceCreator()

// Side by side, as soon as both pages are filled. The player may move them afterwards.
/client/proc/PlaceCreator()
    if(creator_placed || !creator_loaded || !creator_body_loaded)
        return
    creator_placed = 1
    var/list/body_size = splittext("[winget(src, "character_body", "outer-size")]", "x")
    CallCreator("placeWindows", body_size[1])

// Fills the window with the body, again after every change of the race.
/client/proc/FillCreatorBody()
    creator_body_loaded = 1
    var/list/bodies = PlayableBodies()
    var/list/parts = list()
    var/list/rows = list()
    var/list/lines = list()
    var/list/styles = list()
    var/list/hat_rows = list()
    SendStylePictures(character.race)
    var/list/first_colors = list()
    for(var/kind in StyleKinds(character.race))
        styles[kind] = list()
        first_colors[kind] = FirstColor(kind, character.race)
    for(var/sex in bodies[character.race])
        for(var/kind in StyleKinds(character.race))
            styles[kind][sex] = CreatorStyles(kind, character.race, sex)
        hat_rows[sex] = HatRow(character.race, sex)
        parts[sex] = CreatorParts(character.race, sex)
        rows[sex] = HeightRows("[lowertext(character.race)]_[lowertext(sex)]")
        lines[sex] = WidthLines("[lowertext(character.race)]_[lowertext(sex)]")
    var/mob/lobby/lobby = mob
    CallCreatorBody("setBody", json_encode(list(
        "race" = list("name" = character.race, "sexes" = bodies[character.race], "parts" = parts, "rows" = rows, "lines" = lines, "styles" = styles, "specials" = CreatorSpecials(character.race), "hat_rows" = hat_rows),
        "sex" = character.sex,
        "looks" = character.looks,
        "first_colors" = first_colors,
        "height" = character.height,
        "height_steps" = HEIGHT_STEPS,
        "height_pixels" = HEIGHT_PIXELS,
        "width" = character.width,
        "width_steps" = WIDTH_STEPS,
        "is_locked" = istype(lobby) && lobby.is_ready)))
    if(!creator_goods_sent)
        creator_goods_sent = 1
        SendWardrobeGoods()
    SendWardrobe()
    PlaceCreator()

/client/proc/CallCreatorBody(function, argument)
    if(creator_body_loaded)
        src << output(list2params(list(argument)), "character_body.browser:[function]")

// Both windows lock what they hold while the player is ready.
/client/proc/TellReady(is_ready)
    CallCreator("setReady", "[is_ready]")
    CallCreatorBody("setLocked", "[is_ready]")
    SendSlots()

// Each race keeps its own sex and colors until the window closes.
/client/proc/PickRace(new_race)
    if(new_race == character.race || !(new_race in CreatorRaces()))
        return
    creator_bodies[character.race] = list(character.sex, character.looks)
    character.race = new_race
    // The page knows the one from before, if there was one.
    if(!IsBackgroundOf(new_race, character.background))
        character.background = ""
    character.looks = list()
    var/list/earlier = creator_bodies[new_race]
    if(earlier)
        character.sex = earlier[1]
        character.looks = earlier[2]
    if(!ValidCreatorBody(new_race, character.sex))
        var/list/bodies = PlayableBodies()
        var/list/sexes = bodies[new_race]
        character.sex = sexes[1]
    if(creator_body_loaded)
        FillCreatorBody()

/client/proc/ReadBody(raw)
    var/list/data
    try
        data = json_decode(raw)
    catch
        data = null
    // An answer about the race before the last click is too late.
    if(!istype(data, /list) || data["race"] != character.race || !ValidCreatorBody(character.race, data["sex"]))
        return
    character.sex = data["sex"]
    character.looks = CleanLooks(data["looks"])
    character.height = CleanHeight(data["height"])
    character.width = CleanWidth(data["width"])
    SaveCharacter()
    CallCreatorBody("bodySaved", raw)

/client/proc/CallCreator(function, argument)
    if(creator_loaded)
        src << output(list2params(list(argument)), "character.browser:[function]")

/client/proc/CreatorMessage(message)
    CallCreator("showMessage", message)
    if(title_ready)
        src << output(list2params(list(message)), "titlebrowser:showNotice")

// ---- Receiving the answer

/client/proc/HandleCreator(list/fields)
    var/mob/lobby/lobby = mob
    if(!istype(lobby))
        return
    // This one comes from the pages of the main window.
    if(fields["creator"] == "leave")
        LeaveCreator()
        return
    if(fields["creator"] == "ready")
        SwitchReady()
        return
    if(!creator_loaded)
        return
    if(fields["creator"] == "done")
        if(creator_leaving)
            CloseCreator()
        return
    if(fields["creator"] == "looks")
        SendLooks(fields["names"], fields["sex"], fields["again"])
        return
    if(fields["creator"] == "styles")
        SendStylePictures(character.race, 1)
        return
    if(lobby.is_ready)
        return
    if(fields["creator"] == "wear")
        ReadWardrobe(fields["data"])
        return
    if(fields["creator"] == "race")
        PickRace(fields["race"])
        SaveCharacter()
        return
    if(fields["creator"] == "body")
        ReadBody(fields["data"])
        return
    if(fields["creator"] != "piece")
        return
    var/number = text2num(fields["number"])
    var/total = text2num(fields["total"])
    if(!isnum(number) || !isnum(total) || total > MAX_CREATOR_PIECES)
        return
    if(number == 1)
        creator_pieces = list()
    if(!creator_pieces || number != creator_pieces.len + 1)
        return
    creator_pieces += "[fields["data"]]"
    if(number < total)
        CallCreator("sendPiece", "[number + 1]")
        return
    var/answer = jointext(creator_pieces, "")
    creator_pieces = null
    var/list/data
    try
        data = json_decode(answer)
    catch
        data = null
    if(!istype(data, /list))
        CreatorMessage("Something went wrong. Please try again.")
        return
    KeepDraft(data)
    SaveCharacter()
    CallCreator("draftSaved", "1")

// Ready, Cancel Ready or Join on the title screen.
/client/proc/SwitchReady()
    var/mob/lobby/lobby = mob
    if(!istype(lobby))
        return
    if(lobby.is_ready)
        lobby.is_ready = 0
        TellReady(0)
        game_round.LobbyChanged()
        return
    // The click on the title screen closes the creator. Wait for its last changes.
    if(!FinishCreator())
        return
    lobby = mob
    if(lobby.is_ready)
        return
    if(!character)
        LoadCharacter()
    if(!characters[character_slot])
        ShowSlots()
        CreatorMessage("Choose a slot for your first character.")
        return
    var/problem = CheckCharacter()
    if(problem)
        // Open the creator, so the player can correct it, and say it on the title screen too.
        creator_problem = problem
        ShowCreator()
        CreatorMessage(problem)
        return
    switch(game_round.state)
        if(ROUND_LOBBY)
            lobby.is_ready = 1
            TellReady(1)
            game_round.LobbyChanged()
        if(ROUND_RUNNING)
            EnterRound()
        else
            CreatorMessage("This round is over. You can join the next one.")

// Keeps unfinished work as it is. "Ready" checks everything.
/client/proc/KeepDraft(list/data)
    character.name = CleanDraftName(data["name"])
    PickRace(data["race"])
    if(data["combat_class"] in ClassTexts())
        character.combat_class = data["combat_class"]
    if(IsBackgroundOf(character.race, data["background"]) && !BackgroundProblem(data["background"], character.alignment))
        character.background = data["background"]
    // Those come from the other window.
    data["outfitter"] = character.outfitter
    data["loadout"] = character.loadout
    CountCredits()
    character.Buy(data)
    SendWardrobe()
    character.name_color = ValidTextColor(data["name_color"]) ? ReadableNameColor(data["name_color"]) : null
    character.description = CleanDraftDescription(data["description"])
    character.about = CleanDraftDescription(data["about"])

// At most one space between letters (Serijas).
/proc/CleanDraftName(raw)
    var/static/regex/spaces = regex(@" {2,}", "g")
    return istext(raw) ? trimtext(copytext_char(trimtext(spaces.Replace(raw, " ")), 1, 25)) : ""

/proc/CleanDraftDescription(raw)
    return copytext_char(CleanDescription(raw), 1, MAX_DRAFT_LENGTH + 1)

// Returns what is wrong with the character, or null.
/client/proc/CheckCharacter()
    if(!ValidCreatorBody(character.race, character.sex))
        return "Choose a race and a body."
    return character.BackgroundMissing() || NameProblem(character.name) || DescriptionProblem(character.description) || DescriptionProblem(character.about, "text About")

/proc/ValidCreatorBody(race, sex)
    if(!(race in CreatorRaces()))
        return 0
    var/list/bodies = PlayableBodies()
    return sex in bodies[race]

/client/proc/NameProblem(username)
    if(!length(username))
        return "This character has no name yet. Type a name, then press Ready again."
    if(!ValidPlayerName(username))
        return "Use 1-24 letters, numbers, spaces, underscores or hyphens for the name. Start with a letter or number."
    if(!AdminRankFor(key) && findtext(ckey(username), "admin") == 1)
        return "Names starting with Admin are reserved. Choose another name."
    if(NameInUse(username, src))
        return "That name is already in use. Choose another name."
    // A Persistent World tells the characters of a player apart by their names.
    for(var/datum/character/other in characters)
        if(other != character && ckey(other.name) == ckey(username))
            return "Another of your characters has that name. Choose another name."
    return null

// Keeps names readable on the dark chat. The window previews the same rule.
/proc/ReadableNameColor(color)
    var/red = text2num(copytext(color, 2, 4), 16)
    var/green = text2num(copytext(color, 4, 6), 16)
    var/blue = text2num(copytext(color, 6, 8), 16)
    var/brightness = red * 0.299 + green * 0.587 + blue * 0.114
    if(brightness >= 110)
        return color
    return MixColors(color, "#FFFFFF", (110 - brightness) / (255 - brightness))

// ---- Descriptions

/proc/CleanDescription(raw)
    return trimtext(replacetext(istext(raw) ? raw : "", ascii2text(13), ""))

/proc/DescriptionProblem(description, what = "description")
    var/static/regex/tags = regex(@"\[/?[biu]\]|\[c=#[0-9A-Fa-f]{6}\]|\[/c\]", "g")
    if(length_char(tags.Replace(description, "")) > MAX_DESCRIPTION_LENGTH)
        return "The [what] is too long. The limit is [MAX_DESCRIPTION_LENGTH] characters."
    var/list/lines = splittext(description, "\n")
    if(lines.len > MAX_DESCRIPTION_LINES)
        return "The [what] has too many lines. The limit is [MAX_DESCRIPTION_LINES]."
    return null

// Only the tags produced here can enter the chat, and each one is closed again.
/proc/FormatDescription(raw)
    var/static/regex/tag = regex(@"\[(/?)([biu])\]|\[c=(#[0-9A-Fa-f]{6})\]|\[/c\]")
    var/list/pieces = list()
    var/list/styles = list("b" = 0, "i" = 0, "u" = 0)
    var/color
    var/start = 1
    while(tag.Find(raw, start))
        pieces += StyledPart(copytext(raw, start, tag.index), styles, color)
        if(tag.group[2])
            styles[tag.group[2]] = !tag.group[1]
        else
            // The end of a color has none, which brings back the normal one.
            color = tag.group[3] ? ReadableNameColor(tag.group[3]) : null
        start = tag.index + length(tag.match)
    pieces += StyledPart(copytext(raw, start), styles, color)
    return replacetext(jointext(pieces, ""), "\n", "<br>")

/proc/StyledPart(part, list/styles, color)
    if(!length(part))
        return ""
    var/result = html_encode(part)
    if(styles["u"])
        result = "<u>[result]</u>"
    // Inside bold and italic, because those have colors of their own.
    if(color)
        result = "<span style='color:[color]'>[result]</span>"
    if(styles["i"])
        result = "<i>[result]</i>"
    if(styles["b"])
        result = "<b>[result]</b>"
    return result
// What someone reads after "Look at".
/atom/proc/LookText()
    return "[NameMarkup()]: [html_encode(desc)]"

/mob/player/LookText()
    if(!length(description))
        return ..()
    return "[NameMarkup()]<br>[FormatDescription(description)]"

// The name as the chat shows it, for example with "'s" as its ending.
/atom/proc/NameMarkup(ending = "")
    return "<b>[html_encode(name)][ending]</b>"

/mob/player/NameMarkup(ending = "")
    if(!name_color)
        return ..()
    return "<b style='color:[name_color]'>[html_encode(name)][ending]</b>"

// ---- Entering the game

/mob/player
    var/name_color
    var/description = ""
    var/about = ""
    var/combat_class
    var/background

/mob/player/proc/ApplyCharacter(datum/character/character)
    name = character.name
    name_color = character.name_color
    description = character.description
    about = character.about
    combat_class = character.combat_class
    background = character.background
    build = character.build.Copy()
    attributes = character.AllAttributes()
    body_height = character.height
    body_width = character.width
    SetBody(character.race, character.sex)
    SetLooks(character.looks)
    chosen_body = "[character.race] [character.sex]"

// Belongs to the client, because the lobby mob is deleted on the way.
/client/proc/EnterRound()
    // In a Persistent World, everyone returns to where they were.
    var/turf/start = game_round.is_persistent ? world_save.PlayerPlace(src) : null
    if(!start)
        start = AvailableSpawn()
    if(!start)
        var/mob/lobby/lobby = mob
        lobby.is_ready = 0
        TellReady(0)
        CreatorMessage("The spawn area is full. Try again shortly.")
        return
    // The credits may be others than when the creator was open, for example in a Universe.
    CountCredits()
    character.Buy(character.Wishes())
    var/list/kit = character.Packing()
    var/mob/player/avatar = new(start)
    avatar.ApplyCharacter(character)
    if(game_round.is_persistent)
        world_save.RestorePlayer(avatar, ckey)
    CloseCreator()
    avatar.credits += character.PayForRound()
    avatar.TakeStartGear(kit)
    SaveCharacter()
    mob = avatar
    avatar.ChatLine("You have [avatar.credits] credits.")

// ---- Saving: one file for each slot, see CharacterSlots.dm

/client/proc/CharacterPath(number)
    // Guest keys change between connections and cannot own a save file.
    if(IsGuestAccount(key))
        return null
    // The first one has no number, because it is older than the slots.
    return "data/players/[ckey]/character[number > 1 ? "_[number]" : ""].sav"

/client/proc/SaveCharacter()
    KeepCharacter()
    var/path = CharacterPath(character_slot)
    if(!path)
        return
    var/savefile/file = new(path)
    file["version"] << 2
    file["name"] << character.name
    file["race"] << character.race
    file["sex"] << character.sex
    file["looks"] << character.looks
    file["height"] << character.height
    file["width"] << character.width
    file["combat_class"] << character.combat_class
    file["background"] << character.background
    file["alignment"] << character.alignment
    file["competency"] << character.competency
    file["extra_points"] << character.extra_points
    file["learned"] << character.learned
    file["wishes"] << character.Wishes()
    file["name_color"] << character.name_color
    file["description"] << character.description
    file["about"] << character.about

// The character in a slot, or null.
/client/proc/ReadCharacter(number)
    var/path = CharacterPath(number)
    if(!path || !fexists(path))
        return null
    var/datum/character/character = new
    var/savefile/file = new(path)
    var/saved_name
    var/race
    var/sex
    var/list/looks
    var/height
    var/width
    var/combat_class
    var/background
    var/alignment
    var/version
    var/competency
    var/list/extra_points
    var/list/learned
    var/list/wishes
    var/color
    var/description
    var/about
    file["name"] >> saved_name
    file["race"] >> race
    file["sex"] >> sex
    file["looks"] >> looks
    file["height"] >> height
    file["width"] >> width
    file["combat_class"] >> combat_class
    file["background"] >> background
    file["alignment"] >> alignment
    file["version"] >> version
    file["competency"] >> competency
    file["extra_points"] >> extra_points
    file["learned"] >> learned
    file["wishes"] >> wishes
    file["name_color"] >> color
    file["description"] >> description
    file["about"] >> about
    // Check every value, so a damaged file can never break the window.
    character.name = CleanDraftName(saved_name)

    if(ValidCreatorBody(race, sex))
        character.race = race
        character.sex = sex
        character.looks = CleanLooks(looks)
    character.height = CleanHeight(height)
    character.width = CleanWidth(width)
    if(combat_class in ClassTexts())
        character.combat_class = combat_class
    // Older characters can have one that belongs to another race today. They choose again.
    if(IsBackgroundOf(character.race, background))
        character.background = background
    character.alignment = CleanAlignment(alignment)
    // In the first version, competency was the number of skill points.
    if(isnum(version) && version >= 2)
        character.competency = CleanCompetency(competency)
        if(istype(extra_points, /list))
            for(var/for_class in SkillTrees())
                var/points = WantedNumber(extra_points[for_class], MAX_EXTRA_POINTS)
                if(points)
                    character.extra_points[for_class] = points
        if(istype(learned, /list))
            for(var/for_class in SkillTrees())
                // Paid already, so any number of points will do.
                var/list/build = CleanBuild(for_class, learned[for_class], 100)
                if(build.len)
                    character.learned[for_class] = build
        if(istype(wishes, /list))
            CountCredits(character)
            character.Buy(wishes)
    if(ValidTextColor(color))
        character.name_color = color
    character.description = CleanDraftDescription(description)
    character.about = CleanDraftDescription(about)
    return character
