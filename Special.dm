// SPECIAL. What only one race has: tattoos, crests, plates and so on. This file is only the list:
// change it freely. The tutorial "Hairstyles, outfits and armor" explains it step by step.
//
// Each block is one selector with a color in the creator:
//
//   "human_tattoos" = list(                    its name in saved games: never change this later
//       "name" = "Tattoos",                    what players read above it
//       "race" = "Human",                      who has it
//       "file" = 'special/human_tattoos.dmi',  its pictures
//       "color" = "#1F2A38",                   the color of a new character
//       "styles" = list(                       what players scroll through, in this order
//           "None" = "",                       "" shows nothing
//           "Sleeve" = "sleeve",               the states sleeve_male and sleeve_female in the file
//           "Second tattoo" = "second")),      an empty slot: paint second_male and second_female
//
// The first style is what everybody has who never chose any. The order of the blocks is the order
// in the creator, and from the bottom to the top on the body. The eyes, the hair and all clothes
// lie above. Every line but the last one of a list ends with a comma.

/proc/Specials()
    var/static/list/specials = list(
        "human_tattoos" = list(
            "name" = "Tattoos",
            "race" = "Human",
            "file" = 'special/human_tattoos.dmi',
            "color" = "#1F2A38",
            "styles" = list(
                "None" = "",
                "Sleeve" = "sleeve",
                "Second tattoo" = "second")),
        "asari_crest" = list(
            "name" = "Crest",
            "race" = "Asari",
            "file" = 'special/asari_crest.dmi',
            "color" = "#8E5BC8",
            "styles" = list(
                "Like the skin" = "",
                "Standard" = "standard",
                "Second crest" = "second")),
        "asari_face_markings" = list(
            "name" = "Face markings",
            "race" = "Asari",
            "file" = 'special/asari_face_markings.dmi',
            "color" = "#F0F4FF",
            "styles" = list(
                "None" = "",
                "Standard" = "standard",
                "Second markings" = "second")),
        "asari_body_markings" = list(
            "name" = "Body markings",
            "race" = "Asari",
            "file" = 'special/asari_body_markings.dmi',
            "color" = "#2A2F86",
            "styles" = list(
                "None" = "",
                "Standard" = "standard",
                "Second markings" = "second")),
        "turian_face_markings" = list(
            "name" = "Face markings",
            "race" = "Turian",
            "file" = 'special/turian_face_markings.dmi',
            "color" = "#3A78C8",
            "styles" = list(
                "None" = "",
                "Standard" = "standard",
                "Second markings" = "second")),
        "salarian_morphs" = list(
            "name" = "Morphs",
            "race" = "Salarian",
            "file" = 'special/salarian_morphs.dmi',
            "color" = "#3E6B4A",
            "styles" = list(
                "Standard" = "standard",
                "Second morph" = "second",
                "None" = "")),
        // "covers": the skin tone is measured beside the plates, not on them.
        "krogan_plates" = list(
            "name" = "Plates",
            "race" = "Krogan",
            "file" = 'special/krogan_plates.dmi',
            "color" = "#8C4130",
            "covers" = 1,
            "styles" = list(
                "Standard" = "standard",
                "Second plates" = "second")),
        "quarian_eye_glow" = list(
            "name" = "Eye Glow",
            "race" = "Quarian",
            "file" = 'special/quarian_eye_glow.dmi',
            "color" = "#BFE8FF",
            "styles" = list(
                "Corona" = "corona",
                "Second glow" = "second",
                "None" = "")))
    return specials

// Switches: a choice without a picture. The first one is what everybody has who never chose.
// The game does nothing with them yet. A character has them as looks["quarian_origin"].
/proc/SpecialSwitches()
    var/static/list/switches = list(
        "quarian_origin" = list(
            "name" = "Origin",
            "race" = "Quarian",
            "choices" = list(
                "Migrant Fleet" = "fleet",
                "Sol-born" = "sol")))
    return switches
