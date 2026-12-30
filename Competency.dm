// Competency: the currency a player earns by playing. Included by Character.dm.
//   Skill points   for one class, stay unlocked, final when the player joins a round
//   Attributes     can be given back for their full price at any time
//   Credits        to start the next round with, final when the player joins
// Competency can never be turned into anything else, and nothing turns back into it
// except attributes. Armor and weapons for the next round can be paid with it as well,
// see Loadout.dm.
// Nothing in the game earns Competency yet, only the admin tool below gives it.
// Attributes and credits have no effect in the game yet.

// Far more than anyone needs, so that a typing mistake does no harm.
#define MAX_COMPETENCY 100000
// What a new character has. Enough for a skill point or for credits, but not for both.
#define START_COMPETENCY 30
// What everyone has when they join a round. Bought credits come on top.
#define START_CREDITS 500

// Skill points that every class has for free, and how many more can be bought for each.
// Together 12.
#define CLASS_POINTS 1
#define MAX_EXTRA_POINTS 11
#define SKILL_POINT_PRICE 20

#define MAX_ATTRIBUTE 5
#define ATTRIBUTE_PRICE 10

// Credits = price. A character takes one of these or none, so nobody can exchange
// everything they have.
/proc/CreditOffers()
    var/static/list/offers = list("500" = 15, "1000" = 25)
    return offers

// Each attribute goes from 0 to MAX_ATTRIBUTE.
/proc/AttributeTexts()
    var/static/list/texts = list(
        "Strength" = "Lifting, carrying, breaking things open, and holding on when someone pulls the other way.",
        "Endurance" = "Pain, hunger, bad air and long shifts. How much you take before you have to sit down.",
        "Agility" = "Quick feet and steady hands: climbing, dodging, aiming, and slipping through a closing door.",
        "Intellect" = "Learning, remembering and working things out, from star charts to somebody else's encryption.",
        "Willpower" = "Staying calm under pressure, resisting fear and pain, and keeping control over biotics.")
    return texts

/proc/CleanCompetency(value)
    return isnum(value) ? clamp(round(value, 1), 0, MAX_COMPETENCY) : 0

/datum/character
    // Everything the character owns. What attributes and the plans below cost is still
    // part of it, because all of that can be undone.
    var/competency = START_COMPETENCY
    // Class = points that were bought and are final.
    var/list/extra_points = list()
    // Class = skills that are final.
    var/list/learned = list()
    // Name = rank.
    var/list/attributes = list()
    // Plans for the next round: class = points, and one of CreditOffers() or "".
    var/list/new_points = list()
    var/start_credits = ""
    // Credits without those that are bought now, see CountCredits().
    var/tmp/credits_before = START_CREDITS

// Skill points for a class, with the planned ones.
/datum/character/proc/SkillPoints(for_class)
    return CLASS_POINTS + extra_points[for_class] + new_points[for_class]

// Takes over what the window or a file wants, as far as it is allowed and affordable.
/datum/character/proc/Buy(list/wishes)
    var/list/wanted_attributes = wishes["attributes"]
    var/list/wanted_points = wishes["new_points"]
    var/left = competency
    attributes = list()
    new_points = list()
    start_credits = ""
    if(istype(wanted_attributes, /list))
        for(var/attribute in AttributeTexts())
            var/rank = WantedNumber(wanted_attributes[attribute], min(MAX_ATTRIBUTE, left / ATTRIBUTE_PRICE))
            if(rank)
                attributes[attribute] = rank
                left -= rank * ATTRIBUTE_PRICE
    if(istype(wanted_points, /list))
        for(var/for_class in SkillTrees())
            var/points = WantedNumber(wanted_points[for_class], min(MAX_EXTRA_POINTS - extra_points[for_class], left / SKILL_POINT_PRICE))
            if(points)
                new_points[for_class] = points
                left -= points * SKILL_POINT_PRICE
    var/list/offers = CreditOffers()
    var/offer = wishes["start_credits"]
    if(istext(offer) && offers[offer] && offers[offer] <= left)
        start_credits = offer
        left -= offers[offer]
    KeepWardrobe(wishes["outfitter"], wishes["loadout"], left)
    build = CleanBuild(combat_class, wishes["build"], SkillPoints(combat_class), learned[combat_class])

/proc/WantedNumber(value, most)
    return isnum(value) ? clamp(round(value), 0, max(0, round(most))) : 0

// The same wishes again, after something else has changed.
/datum/character/proc/Wishes()
    return list("attributes" = attributes, "new_points" = new_points, "start_credits" = start_credits, "build" = build, "outfitter" = outfitter, "loadout" = loadout)

// What is left after everything that is planned.
/datum/character/proc/CompetencyLeft()
    . = competency - LoadoutCompetency()
    for(var/attribute in attributes)
        . -= attributes[attribute] * ATTRIBUTE_PRICE
    for(var/for_class in new_points)
        . -= new_points[for_class] * SKILL_POINT_PRICE
    if(start_credits)
        var/list/offers = CreditOffers()
        . -= offers[start_credits]

// What a character is born with, on top of what was bought. It can't be taken away (Serijas).
// Claude's draft.
/proc/RaceAttributes(race)
    var/static/list/gifts = list(
        "Human" = list("Agility" = 1, "Willpower" = 1),
        "Asari" = list("Intellect" = 1, "Willpower" = 1),
        "Turian" = list("Strength" = 1, "Willpower" = 1),
        "Krogan" = list("Strength" = 1, "Endurance" = 1),
        "Salarian" = list("Agility" = 1, "Intellect" = 1),
        "Quarian" = list("Endurance" = 1, "Intellect" = 1))
    return gifts[race] || list()

// Bought and inborn together.
/datum/character/proc/AllAttributes()
    var/list/all = attributes.Copy()
    var/list/gifts = RaceAttributes(race)
    for(var/attribute in gifts)
        all[attribute] += gifts[attribute]
    return all

// The player joins a round: the plans and the skills of the chosen class become final.
// Returns the credits that were bought, less those that the loadout costs.
/datum/character/proc/PayForRound()
    var/list/offers = CreditOffers()
    var/credits = 0
    for(var/for_class in new_points)
        extra_points[for_class] += new_points[for_class]
        competency -= new_points[for_class] * SKILL_POINT_PRICE
    if(start_credits)
        credits = text2num(start_credits)
        competency -= offers[start_credits]
    competency -= LoadoutCompetency()
    credits -= LoadoutCredits()
    new_points = list()
    start_credits = ""
    loadout = list()
    if(build.len)
        learned[combat_class] = build.Copy()
    return credits

// ---- In the game

/mob/player
    var/list/attributes = list()
    var/credits = START_CREDITS

// What the character has when it joins, without bought credits. A Persistent World
// remembers what it had there.
/client/proc/CreditsBefore(datum/character/one = character)
    var/list/record = game_round.is_persistent ? world_save.people[world_save.CharacterId(ckey, one.name)] : null
    var/list/values = record ? record["values"] : null
    return values && isnum(values["credits"]) ? values["credits"] : START_CREDITS

// Before every Buy(), because the loadout can be paid with credits.
/client/proc/CountCredits(datum/character/one = character)
    one.credits_before = CreditsBefore(one)

/mob/player/proc/AttributeRank(attribute)
    return attributes[attribute] || 0

// Everything that changes the Competency of a player goes through here.
/client/proc/SetCompetency(value)
    if(!character)
        LoadCharacter()
    character.competency = CleanCompetency(value)
    CountCredits()
    character.Buy(character.Wishes())
    SaveCharacter()
    CallCreator("setCompetency", json_encode(character.Wishes() + list("competency" = character.competency)))
    SendWardrobe()

// ---- The tool for the host and full admins, also on the title screen

/client/proc/ChangeCompetency()
    set name = "Set Competency"
    set category = "Admin"
    var/client/target = AskWhoseCharacter("Competency")
    if(!target)
        return
    var/amount = AskNumber("[target.key] has [target.character.competency] Competency, with everything that can still be undone. How much, from 0 to [MAX_COMPETENCY]?", "Competency", target.character.competency)
    if(!isnum(amount) || !target || !MaySetMode())
        return
    target.SetCompetency(amount)
    LogAdmin("set [target.key] to [target.character.competency] Competency")
