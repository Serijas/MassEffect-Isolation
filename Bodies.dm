// The empty bodies of all playable races. Included by Mobs.dm.
//
// Bodies.dmi has one state for each body, named "race_sex", with four directions.
// They wear nothing and have no face: clothes, eyes and hair go on top later.
// SkinTone.dm gives them the color the player chose, BodyHeight.dm the height
// and BodyWidth.dm the width.
#include "SkinTone.dm"
#include "BodyHeight.dm"
#include "BodyWidth.dm"

/mob/player
    var/race = "Human"
    var/sex = "Male"

// Every playable race and the sexes it has.
/proc/PlayableBodies()
    var/static/list/bodies = list(
        "Human" = list("Male", "Female"),
        "Asari" = list("Female"),
        "Turian" = list("Male", "Female"),
        "Salarian" = list("Male", "Female"),
        "Quarian" = list("Male", "Female"),
        "Krogan" = list("Male", "Female"))
    return bodies

/mob/player/proc/SetBody(new_race, new_sex)
    var/list/bodies = PlayableBodies()
    var/list/sexes = bodies[new_race]
    if(!sexes || !(new_sex in sexes))
        return 0
    // The looks of another race mean other colors.
    if(new_race != race)
        looks = list()
    race = new_race
    FitBody()
    sex = new_sex
    gender = sex == "Male" ? MALE : FEMALE
    icon_state = "[lowertext(race)]_[lowertext(sex)]"
    ShowLooks()
    return 1
