// ARMOR and helmets. This file is only the list: change it freely. The tutorial "Hairstyles, outfits
// and armor" explains it step by step. What armor does with a hit is in Gear.dm.
//
//   /obj/item/armor/light          its name in saved games: never change this later
//       name = "Light armor"       what players read, change it whenever you like
//       desc = "Plates."           the text below the name
//       icon_state = "armor_light" its picture in Clothes.dmi, and with _male or _female at the
//                                  end in worn\human.dmi, worn\asari.dmi and so on
//       max_points = 40            how much it can take. Both numbers are the same
//       points = 40
//       price = 600                in credits, whole numbers only. Without this line the Loadout
//                                  does not sell it
//       hides_hair = "all"         for helmets that cover the hair
//
// A new helmet begins with /obj/item/armor/helmet/ and a new armor with /obj/item/armor/.
// The order here is the order in the Loadout. After changing points, the sheet "ME5 weapons,
// damage and health" needs the same numbers (Serijas).

// ---- Armor

/obj/item/armor/light
    name = "Light armor"
    desc = "Plates that take the worst out of a hit. Once they are broken, only a repair helps."
    icon_state = "armor_light"
    max_points = 40
    points = 40
    price = 600

/obj/item/armor/medium
    name = "Medium armor"
    desc = "Plates that take the worst out of a hit. Once they are broken, only a repair helps."
    icon_state = "armor_medium"
    max_points = 60
    points = 60
    price = 900

/obj/item/armor/heavy
    name = "Heavy armor"
    desc = "Plates that take the worst out of a hit. Once they are broken, only a repair helps."
    icon_state = "armor_heavy"
    max_points = 100
    points = 100
    price = 1400

// ---- Helmets. They only take hits on the head.

/obj/item/armor/helmet/light
    name = "Light helmet"
    desc = "It takes the worst out of a hit on the head. Once it is broken, only a repair helps."
    icon_state = "helmet_light"
    max_points = 15
    points = 15
    price = 300
    hides_hair = "all"

/obj/item/armor/helmet/medium
    name = "Medium helmet"
    desc = "It takes the worst out of a hit on the head. Once it is broken, only a repair helps."
    icon_state = "helmet_medium"
    max_points = 25
    points = 25
    price = 450
    hides_hair = "all"

/obj/item/armor/helmet/heavy
    name = "Heavy helmet"
    desc = "It takes the worst out of a hit on the head. Once it is broken, only a repair helps."
    icon_state = "helmet_heavy"
    max_points = 40
    points = 40
    price = 600
    hides_hair = "all"
