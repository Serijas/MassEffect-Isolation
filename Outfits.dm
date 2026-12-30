// OUTFITS, and things for the face and the head. This file is only the list: change it freely.
// The tutorial "Hairstyles, outfits and armor" explains it step by step. How it works is in Worn.dm.
//
//   /obj/item/bag/outfit/leather_jacket      its name in saved games: never change this later
//       name = "Leather jacket"              what players read, change it whenever you like
//       desc = "A worn jacket."              the text below the name
//       icon_state = "leather_jacket"        its picture in Clothes.dmi, and with _male or _female
//                                            at the end in worn\human.dmi, worn\asari.dmi and so on
//       in_outfitter = 1                     everyone can choose it in the Outfitter
//       for_background = "Pilot"             or: the character with this background wears it
//       hides_hair = "all"                   for hoods. "top" for hats: the hair below them still shows
//
// Without in_outfitter and for_background it stays in the game, but nobody gets it. A race
// without a picture for it does not see it in the Outfitter. The order here is the order there.

// ---- Outfits for everyone, from the Outfitter

/obj/item/bag/outfit/plain_clothes
    name = "Plain clothes"
    desc = "A shirt and trousers that nobody looks at twice."
    icon_state = "plain_clothes"
    in_outfitter = 1

/obj/item/bag/outfit/station_jumpsuit
    name = "Station jumpsuit"
    desc = "One piece, many pockets. Half of every space station wears one of these."
    icon_state = "station_jumpsuit"
    in_outfitter = 1

/obj/item/bag/outfit/work_overalls
    name = "Work overalls"
    desc = "Tough cloth for dirty work."
    icon_state = "work_overalls"
    in_outfitter = 1

/obj/item/bag/outfit/leather_jacket
    name = "Leather jacket"
    desc = "A worn jacket over dark clothes."
    icon_state = "leather_jacket"
    in_outfitter = 1

/obj/item/bag/outfit/evening_wear
    name = "Evening wear"
    desc = "For receptions, casinos and other places with a guest list."
    icon_state = "evening_wear"
    in_outfitter = 1

/obj/item/bag/outfit/long_coat
    name = "Long coat"
    desc = "It keeps out the draft of old air vents, and curious looks."
    icon_state = "long_coat"
    in_outfitter = 1

/obj/item/bag/outfit/sports_wear
    name = "Sportswear"
    desc = "Light and easy to move in."
    icon_state = "sports_wear"
    in_outfitter = 1

/obj/item/bag/outfit/traveller_robe
    name = "Traveller's robe"
    desc = "Wide cloth for long journeys between warm and cold ports."
    icon_state = "traveller_robe"
    in_outfitter = 1

// ---- The outfits of the backgrounds. Each one belongs to a single background.

/obj/item/bag/outfit/alliance_fatigues
    name = "Alliance fatigues"
    desc = "Blue service clothing of the Systems Alliance. The rank has been removed."
    icon_state = "alliance_fatigues"
    for_background = "Combatant"

/obj/item/bag/outfit/flight_suit
    name = "Flight suit"
    desc = "A pilot's suit with straps for a harness."
    icon_state = "flight_suit"
    for_background = "Pilot"

/obj/item/bag/outfit/patched_overalls
    name = "Patched overalls"
    desc = "Mended so often that the patches have patches."
    icon_state = "patched_overalls"
    for_background = "Tinkerer"

/obj/item/bag/outfit/medic_scrubs
    name = "Medic scrubs"
    desc = "Clean, simple and easy to wash."
    icon_state = "medic_scrubs"
    for_background = "Medical Assistant"

/obj/item/bag/outfit/drifter_jacket
    name = "Drifter's jacket"
    desc = "It has seen more ports than most captains."
    icon_state = "drifter_jacket"
    for_background = "Drifter"

/obj/item/bag/outfit/merchant_dress
    name = "Merchant's dress"
    desc = "Fine cloth from Thessia. It says that business is going well."
    icon_state = "merchant_dress"
    for_background = "Trader"

/obj/item/bag/outfit/huntress_leathers
    name = "Huntress leathers"
    desc = "Close-fitting training leathers of an asari huntress."
    icon_state = "huntress_leathers"
    for_background = "Huntress Recruit"

/obj/item/bag/outfit/acolyte_robe
    name = "Acolyte's robe"
    desc = "The plain robe of a temple. The cloth still smells of incense."
    icon_state = "acolyte_robe"
    for_background = "Temple Acolyte"

/obj/item/bag/outfit/embassy_attire
    name = "Embassy attire"
    desc = "Formal clothes for long days between offices."
    icon_state = "embassy_attire"
    for_background = "Diplomat's Aide"

/obj/item/bag/outfit/academy_uniform
    name = "Academy uniform"
    desc = "Worn by those who teach biotics, and who know how to duck."
    icon_state = "academy_uniform"
    for_background = "Biotic Teacher"

/obj/item/bag/outfit/guard_uniform
    name = "Guard uniform"
    desc = "A dark blue station uniform. People still straighten up when they see it."
    icon_state = "guard_uniform"
    for_background = "Station Guard"

/obj/item/bag/outfit/legion_fatigues
    name = "Legion fatigues"
    desc = "What a turian conscript wears below the armor."
    icon_state = "legion_fatigues"
    for_background = "Legion Conscript"

/obj/item/bag/outfit/plain_wrap
    name = "Plain wrap"
    desc = "Simple cloth without the colors of any colony."
    icon_state = "plain_wrap"
    for_background = "Barefaced"

/obj/item/bag/outfit/fleet_coveralls
    name = "Fleet coveralls"
    desc = "Coveralls of a ship's engine crew, with old coolant stains."
    icon_state = "fleet_coveralls"
    for_background = "Fleet Mechanic"

/obj/item/bag/outfit/supply_uniform
    name = "Supply uniform"
    desc = "The uniform of an officer who knows where every crate is."
    icon_state = "supply_uniform"
    for_background = "Supply Officer"

/obj/item/bag/outfit/mercenary_harness
    name = "Mercenary harness"
    desc = "Straps and heavy cloth. The company sign has been scratched off."
    icon_state = "mercenary_harness"
    for_background = "Hired Gun"

/obj/item/bag/outfit/clan_hides
    name = "Clan hides"
    desc = "Hides of things that tried to eat their owner."
    icon_state = "clan_hides"
    for_background = "Clan Warrior"

/obj/item/bag/outfit/pit_wraps
    name = "Pit wraps"
    desc = "Wraps and a belt from the fighting pits."
    icon_state = "pit_wraps"
    for_background = "Pit Fighter"

/obj/item/bag/outfit/hauler_apron
    name = "Hauler's apron"
    desc = "A thick apron that sharp metal does not cut."
    icon_state = "hauler_apron"
    for_background = "Scrap Hauler"

/obj/item/bag/outfit/shaman_robe
    name = "Shaman's robe"
    desc = "The robe of someone who carries the stories of a clan."
    icon_state = "shaman_robe"
    for_background = "Shaman's Apprentice"

/obj/item/bag/outfit/lab_coat
    name = "Lab coat"
    desc = "White, except for one stain that nobody could name."
    icon_state = "lab_coat"
    for_background = "Researcher"

/obj/item/bag/outfit/informant_suit
    name = "Informant's suit"
    desc = "Dark, quiet cloth with pockets on the inside."
    icon_state = "informant_suit"
    for_background = "League Informant"
    hides_hair = "all"

/obj/item/bag/outfit/technician_suit
    name = "Technician's suit"
    desc = "It does not conduct electricity. That was tested once."
    icon_state = "technician_suit"
    for_background = "Systems Technician"

/obj/item/bag/outfit/envoy_robes
    name = "Envoy's robes"
    desc = "Robes in the colors of a dalatrass."
    icon_state = "envoy_robes"
    for_background = "Dalatrass Envoy"

/obj/item/bag/outfit/field_medic_coat
    name = "Field medic's coat"
    desc = "A short coat with room for bandages."
    icon_state = "field_medic_coat"
    for_background = "Field Medic"

/obj/item/bag/outfit/pilgrim_suit
    name = "Pilgrim's suit"
    desc = "A sealed suit, a gift from home for the Pilgrimage."
    icon_state = "pilgrim_suit"
    for_background = "Pilgrim"
    hides_hair = "all"

/obj/item/bag/outfit/engineer_suit
    name = "Migrant engineer's suit"
    desc = "A sealed suit with the cloth of the engine crews."
    icon_state = "engineer_suit"
    for_background = "Migrant Engineer"
    hides_hair = "all"

/obj/item/bag/outfit/salvager_suit
    name = "Salvager's suit"
    desc = "A sealed suit with extra layers where wrecks have sharp edges."
    icon_state = "salvager_suit"
    for_background = "Salvager"
    hides_hair = "all"

/obj/item/bag/outfit/marine_suit
    name = "Flotilla marine's suit"
    desc = "A sealed suit in the dark red of the marines. The plates were handed back."
    icon_state = "marine_suit"
    for_background = "Flotilla Marine"
    hides_hair = "all"

/obj/item/bag/outfit/dockhand_suit
    name = "Dockhand's suit"
    desc = "A sealed suit with worn gloves and bright cloth, easy to see between crates."
    icon_state = "dockhand_suit"
    for_background = "Dock Worker"
    hides_hair = "all"

// ---- For the face and the head. They only look good. Helmets that protect are in Armor.dm.
// fits = "face" or "head" is the slot.

/obj/item/clothing/visor
    name = "Visor"
    desc = "A glowing strip of glass in front of one's eyes."
    icon_state = "visor"
    fits = "face"
    in_outfitter = 1

/obj/item/clothing/shades
    name = "Shades"
    desc = "Dark glasses. It is always night in space, but that is not the point."
    icon_state = "shades"
    fits = "face"
    in_outfitter = 1

/obj/item/clothing/goggles
    name = "Goggles"
    desc = "They keep sparks and dust away from the eyes."
    icon_state = "goggles"
    fits = "face"
    in_outfitter = 1

/obj/item/clothing/breather
    name = "Breather mask"
    desc = "A small mask with a filter on each side. The filters are empty."
    icon_state = "breather"
    fits = "face"
    in_outfitter = 1

/obj/item/clothing/scarf
    name = "Scarf"
    desc = "Long enough to hide half of a face."
    icon_state = "scarf"
    fits = "face"
    in_outfitter = 1

/obj/item/clothing/cap
    name = "Cap"
    desc = "A cap with a short brim."
    icon_state = "cap"
    fits = "head"
    in_outfitter = 1
    hides_hair = "top"

/obj/item/clothing/beanie
    name = "Beanie"
    desc = "Warm wool for badly heated decks."
    icon_state = "beanie"
    fits = "head"
    in_outfitter = 1
    hides_hair = "top"

/obj/item/clothing/beret
    name = "Beret"
    desc = "Worn at an angle, or not at all."
    icon_state = "beret"
    fits = "head"
    in_outfitter = 1
    hides_hair = "top"

/obj/item/clothing/headband
    name = "Headband"
    desc = "It keeps sweat out of the eyes."
    icon_state = "headband"
    fits = "head"
    in_outfitter = 1

/obj/item/clothing/headset
    name = "Headset"
    desc = "An old headset. The receiver has been taken out."
    icon_state = "headset"
    fits = "head"
    in_outfitter = 1
