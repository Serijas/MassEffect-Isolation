// EYES. This file is only the list: change it freely. The tutorial "Hairstyles, outfits and armor"
// explains it step by step. How eyes are shown is in Worn.dm.
//
//   "Standard" = "standard"
//    |            |
//    |            its picture: the states standard_male and standard_female in eyes\human.dmi,
//    |            eyes\asari.dmi and so on. Characters are saved with it, so keep it once in use
//    what players read, change it whenever you like
//
// Players scroll through the names in this order. The first one of a race is what everybody has who
// never chose any. Every line but the last one of a list ends with a comma.
//
// "Second shape" is an empty slot: paint its states second_male and second_female.

/proc/EyeShapes()
    var/static/list/shapes = list(
        "Human" = list(
            "Standard" = "standard",
            "Second shape" = "second"),
        "Asari" = list(
            "Standard" = "standard",
            "Second shape" = "second"),
        "Turian" = list(
            "Standard" = "standard",
            "Second shape" = "second"),
        "Krogan" = list(
            "Standard" = "standard",
            "Second shape" = "second"),
        "Salarian" = list(
            "Standard" = "standard",
            "Second shape" = "second"),
        "Quarian" = list(
            "Standard" = "standard",
            "Second shape" = "second"))
    return shapes

// The eye color of a new character.
/proc/FirstEyeColor(race)
    var/static/list/colors = list(
        "Human" = "#5B86A8",
        "Asari" = "#BFE6F2",
        "Turian" = "#58B4E8",
        "Krogan" = "#E0962A",
        "Salarian" = "#7A5FB0",
        "Quarian" = "#E6EEF4")
    return colors[race] || "#808080"

// ---- Only for a new race: the file with its pictures.
/proc/EyeFile(race)
    var/static/list/files = list(
        "Human" = 'eyes/human.dmi',
        "Asari" = 'eyes/asari.dmi',
        "Turian" = 'eyes/turian.dmi',
        "Krogan" = 'eyes/krogan.dmi',
        "Salarian" = 'eyes/salarian.dmi',
        "Quarian" = 'eyes/quarian.dmi')
    return files[race]
