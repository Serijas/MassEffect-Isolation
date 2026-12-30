// HAIRSTYLES. This file is only the list: change it freely. The tutorial "Hairstyles, outfits and
// armor" explains it step by step. How hair is shown is in Worn.dm.
//
//   "Buzz cut" = "buzz_cut"
//    |            |
//    |            its picture: the state buzz_cut_male or buzz_cut_female in hair\human.dmi or
//    |            hair\quarian.dmi. Characters are saved with it, so keep it once it is in use
//    what players read, change it whenever you like
//
// Players scroll through the names in this order. "" is no hair at all. Every line but the last
// one of a list ends with a comma.

/proc/Hairstyles()
    var/static/list/styles = list(
        "Human Male" = list(
            "Bald" = "",
            "Buzz cut" = "buzz_cut",
            "Short crop" = "short_crop",
            "Side part" = "side_part",
            "Swept back" = "swept_back",
            "Tousled" = "tousled",
            "Undercut" = "undercut",
            "Mohawk" = "mohawk",
            "Curls" = "curls",
            "Shoulder length" = "shoulder_length",
            "Ponytail" = "ponytail"),
        "Human Female" = list(
            "Bald" = "",
            "Buzz cut" = "buzz_cut",
            "Pixie cut" = "pixie_cut",
            "Undercut" = "undercut",
            "Bob" = "bob",
            "Curls" = "curls",
            "Shoulder length" = "shoulder_length",
            "Long" = "long",
            "Ponytail" = "ponytail",
            "Bun" = "bun",
            "Braid" = "braid"),
        "Quarian Male" = list(
            "Bald" = "",
            "Buzz cut" = "buzz_cut",
            "Short crop" = "short_crop",
            "Swept back" = "swept_back",
            "Tousled" = "tousled",
            "Undercut" = "undercut",
            "Shoulder length" = "shoulder_length",
            "Ponytail" = "ponytail"),
        "Quarian Female" = list(
            "Bald" = "",
            "Pixie cut" = "pixie_cut",
            "Undercut" = "undercut",
            "Bob" = "bob",
            "Shoulder length" = "shoulder_length",
            "Long" = "long",
            "Ponytail" = "ponytail",
            "Bun" = "bun",
            "Braid" = "braid"))
    return styles

// ---- Only for a new race with hair

// The file with its pictures.
/proc/HairFile(race)
    var/static/list/files = list(
        "Human" = 'hair/human.dmi',
        "Quarian" = 'hair/quarian.dmi')
    return files[race]

// The row where a hat ends, counted from the top of the picture like in Aseprite. Hair above it
// is left out under a hat.
/proc/HatRow(race, sex)
    var/static/list/rows = list(
        "Human Male" = 13,
        "Human Female" = 18,
        "Quarian Male" = 14,
        "Quarian Female" = 14)
    return rows["[race] [sex]"] || 14

// The hair color of a new character.
/proc/FirstHairColor()
    return "#4A3222"
