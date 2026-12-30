// What the tabs Class and Background of the character creator offer and say. Included
// by Character.dm, the texts about the races are there.
// "Name" = "text": the first line is shown brighter, a blank line starts a new
// paragraph. A new entry appears in the creator by itself.

/proc/ClassTexts()
    var/static/list/texts = list(
        "Soldier" = "Specialty: Weapons\n\nSoldiers trust in training, armor and a rifle that is well looked after. No other class handles so many kinds of weapons, and none stays on its feet for longer under fire.\n\nMost armies of the galaxy are built on them. They carry no biotic amp and leave the omni-tool to others, but when a plan falls apart, everyone is glad to have one nearby.",
        "Engineer" = "Specialty: Technology\n\nEngineers fight with the omni-tool. They overload shields, break into systems, send out drones and turn the machines of an enemy against their owner.\n\nBetween two fights they are often even more valuable. A door that will not open, a reactor that runs too hot, a transmitter without a signal: sooner or later, somebody calls for the engineer.",
        "Adept" = "Specialty: Biotics\n\nAdepts are the strongest biotics. Eezo in their nervous system and an implanted amp let them raise and lower mass with a thought: they lift enemies off the ground, throw them, or crush what they hide behind.\n\nThis power has a price. It takes years of training, a lot of food and a clear head, and not everyone feels at ease next to a person who can move a shuttle without touching it.",
        "Vanguard" = "Specialty: Biotics and weapons\n\nVanguards bring biotics and firearms together at the shortest possible distance. They close in before the other side has understood what is happening, and rely on being faster and more frightening.\n\nIt is a class for people who decide quickly. Those who hesitate do not stay vanguards for long.",
        "Sentinel" = "Specialty: Biotics and technology\n\nSentinels command both biotics and the omni-tool. They protect themselves and others with barriers and armor made of hard light, and find an answer to almost every kind of defense.\n\nFew people have the talent for both. Sentinels often lead small teams, because they see a problem from more than one side.",
        "Infiltrator" = "Specialty: Technology and weapons\n\nInfiltrators win before anyone knows that there is a fight. A tactical cloak hides them, their omni-tool opens the way, and a precise rifle does the rest from far away.\n\nThey work alone more often than others and notice what others miss. Many of them would rather not say who trained them.")
    return texts

// The backgrounds that only an experienced character can have: how much Paragon or
// Renegade they ask for, from 1 to 100. One of the two is enough. Leave one out, and only the
// other counts. Every background that is not in this list is open to everyone.
/proc/BackgroundNeeds()
    var/static/list/needs = list(
        "Combatant" = list("Paragon" = 2, "Renegade" = 2))
    return needs

// The backgrounds of each race, and the outfit that each one starts with. Every outfit is worn
// by one background only (Serijas), so it says something about its owner. Outfits.dm has them.
// Which race has which background, and the outfits, are Claude's draft.
/proc/RaceBackgrounds()
    var/static/list/backgrounds = list(
        "Human" = list("Combatant", "Pilot", "Tinkerer", "Medical Assistant", "Drifter"),
        "Asari" = list("Trader", "Huntress Recruit", "Temple Acolyte", "Diplomat's Aide", "Biotic Teacher"),
        "Turian" = list("Station Guard", "Legion Conscript", "Barefaced", "Fleet Mechanic", "Supply Officer"),
        "Krogan" = list("Hired Gun", "Clan Warrior", "Pit Fighter", "Scrap Hauler", "Shaman's Apprentice"),
        "Salarian" = list("Researcher", "League Informant", "Systems Technician", "Dalatrass Envoy", "Field Medic"),
        "Quarian" = list("Pilgrim", "Migrant Engineer", "Salvager", "Flotilla Marine", "Dock Worker"))
    return backgrounds

// The type of the outfit of a background, or null. The outfit says so itself with
// for_background, see Outfits.dm.
/proc/BackgroundOutfit(background)
    var/static/list/outfits
    if(!outfits)
        outfits = list()
        for(var/path in typesof(/obj/item/bag/outfit))
            var/obj/item/outfit = path
            if(initial(outfit.for_background))
                outfits[initial(outfit.for_background)] = path
    return background ? outfits[background] : null

/proc/IsBackgroundOf(race, background)
    var/list/backgrounds = RaceBackgrounds()
    return istext(background) && (background in backgrounds[race])

// Nobody enters the game without a background of their race (Serijas). Returns what is wrong,
// or null.
/datum/character/proc/BackgroundMissing()
    if(!IsBackgroundOf(race, background))
        return "Choose a background for your character. Every race has its own."
    return BackgroundProblem(background, alignment)

// The past of a character: what they did before, as anyone who opens their files could
// read it. Only a hook for roleplay. It is not the job they have in the round, and it
// has no effect in the game.
/proc/BackgroundTexts()
    var/static/list/texts = list(
        "Combatant" = "You learned how to obey orders under pressure, and how to handle yourself in armed combat. Though you never took up a leading role, you feel yourself steadily growing into it.",
        "Pilot" = "You learned to operate and fly commercial shuttles for a living. You have probably done one or the other odd job along the way, honing your skills with every flight.",
        "Tinkerer" = "You spent most of your time growing up surrounded by scavenged technology, repairing and maintaining small machinery and devices.",
        "Medical Assistant" = "You learned how to close wounds and apply medi-gel efficiently. You have seen people on their worst days, and you know how to keep your hands steady while others panic.",
        "Researcher" = "You spent years around laboratories, dig sites and archives, collecting samples and writing down what others overlooked. Asking one more question became a habit.",
        "Station Guard" = "You walked patrols, checked papers and settled arguments before they turned into fights. You still notice who enters a room, and who leaves it in a hurry.",
        "Dock Worker" = "You loaded and unloaded ships from all over the galaxy. You learned how cargo is packed, what it is worth, and how people look when something is missing from the list.",
        "Hired Gun" = "You were paid to protect people, or to frighten them. The contracts were short, the employers changed, and you picked up a few stories that you do not tell everyone.",
        "Trader" = "You bought where things were cheap and sold where they were rare. You learned to haggle in more than one language, and somebody out there probably still remembers your name.",
        "Drifter" = "You never stayed in one place for long. You took the work that was there, slept where there was room, and got to know the galaxy from its less polished side.",
        "Huntress Recruit" = "You trained with the huntresses of Thessia: patience first, then speed, then everything else. You left before the last oath, and people keep asking you why.",
        "Temple Acolyte" = "You swept the floors of a temple, copied old verses and listened to people who had nobody else to talk to. You learned that most of them do not want an answer.",
        "Diplomat's Aide" = "You carried the papers, remembered the names and knew who must never sit beside whom. The important words were always spoken by somebody else.",
        "Biotic Teacher" = "You taught children to hold a cup in the air without breaking it, and later how to do the same with a person. You have the patience, and a few old bruises.",
        "Legion Conscript" = "You served your years like every turian does. You can march, dig, clean a rifle in the dark and sleep while standing. What comes after that, nobody taught you.",
        "Barefaced" = "You wear no colony paint. Perhaps it was your choice, perhaps your family's shame. Other turians notice it before they hear your name.",
        "Fleet Mechanic" = "You kept the engines of a warship running. You learned to tell from its sound what a machine needs, and that an officer always needs it an hour ago.",
        "Supply Officer" = "You counted rations, spare parts and blankets for people you never met. You know what is missing before anyone asks, and what it is worth to those who do.",
        "Clan Warrior" = "You passed your Rite and fought for your clan on Tuchanka. The scars have names, and so do most of those who gave them to you.",
        "Pit Fighter" = "You fought in front of a crowd for money, food or a bet of someone else. You learned how to fall, how to win, and how to make both look good.",
        "Scrap Hauler" = "You pulled metal out of ruins that were older than your grandfather's grudges. You know what explodes, what sells, and what does both.",
        "Shaman's Apprentice" = "You learned the songs and the names of the dead, and which story ends an argument between two clans. The shaman said that you talk too much for the task.",
        "League Informant" = "You listened in bars, waiting rooms and on open channels, and wrote short reports for people without names. Some of them may still read about you.",
        "Systems Technician" = "You kept the networks of a station alive, mostly by turning off what others had turned on. You trust a log more than a witness.",
        "Dalatrass Envoy" = "You carried the words of your dalatrass to families who did not want to hear them. You remember contracts the way others remember songs.",
        "Field Medic" = "You worked where the hospital was a tent and the next transport was late. You decide quickly who can wait, and you do not forget the ones who could not.",
        "Pilgrim" = "You left the Fleet to find something worth bringing back. Your suit is a gift from many hands, and every message from home asks politely how it is going.",
        "Migrant Engineer" = "You grew up between engines that were older than everyone aboard. You can keep almost anything running with what others throw away.",
        "Salvager" = "You climbed through dead ships and took what the living could use. You learned to move slowly, to check every seal twice, and to leave some doors closed.",
        "Flotilla Marine" = "You stood guard at airlocks and boarded ships that did not answer. In the Fleet a single hole in a suit can kill, so you learned to be careful before you learned to shoot.")
    return texts
