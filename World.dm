/world
    name = "Development Server"
    fps = 25
    icon_size = 64
    // Keep tile gliding independent of dynamically created HUD objects.
    movement_mode = TILE_MOVEMENT_MODE
    turf = /turf/floor
    mob = /mob/lobby

/world/New()
    ..()
    world.log << "World initialized."
    spawn(0)
        RunClock()
    spawn(0)
        game_round.Run()
    spawn(0)
        RunCombat()
    spawn(0)
        CheckCustomization()

// Galactic Standard Time: 100 seconds a minute, 100 minutes an hour, 20 hours
// a day. Every round and every new Universe begins at this moment. A Universe
// goes on from where it was saved.
#define GST_START_YEAR 2206
#define GST_START_DAY 1
#define GST_START_HOUR 7
#define GST_SECONDS_PER_MINUTE 100
#define GST_MINUTES_PER_HOUR 100
#define GST_HOURS_PER_DAY 20
#define GST_DAYS_PER_YEAR 345
// The speed of the clock: 1.5 means that a day lasts 40 real minutes.
#define GST_DAYS_PER_REAL_HOUR 1.5

#define GST_SECONDS_PER_DAY (GST_HOURS_PER_DAY * GST_MINUTES_PER_HOUR * GST_SECONDS_PER_MINUTE)
// Tenths of a real second, like world.time.
#define GST_DAY_LENGTH (36000 / GST_DAYS_PER_REAL_HOUR)

// A moment is a list with year, day and time, the time in seconds since midnight.
// They are separate because one large number would lose its last digits.
/proc/FirstMoment()
    return list("year" = GST_START_YEAR, "day" = GST_START_DAY, "time" = GST_START_HOUR * GST_MINUTES_PER_HOUR * GST_SECONDS_PER_MINUTE)

/proc/IsMoment(list/data)
    return IsWhole(data["year"], 1, 1000000) && IsWhole(data["day"], 1, GST_DAYS_PER_YEAR) && IsWhole(data["time"], 0, GST_SECONDS_PER_DAY - 1)

/proc/IsWhole(number, lowest, highest)
    return isnum(number) && number == round(number) && number >= lowest && number <= highest

/datum/game_round
    // The moment at start_time.
    var/list/first_moment

// Only for a Universe that goes on.
/datum/game_round/proc/SetClock(list/data)
    first_moment = list("year" = data["year"], "day" = data["day"], "time" = data["time"])
    start_time = world.time

// Now, in the game. The clock stands still until the round begins.
/proc/GalacticMoment()
    var/list/moment = game_round.first_moment || FirstMoment()
    var/elapsed = game_round.state == ROUND_LOBBY ? 0 : world.time - game_round.start_time
    var/days = round(elapsed / GST_DAY_LENGTH)
    var/time = moment["time"] + round((elapsed - days * GST_DAY_LENGTH) / GST_DAY_LENGTH * GST_SECONDS_PER_DAY)
    if(time >= GST_SECONDS_PER_DAY)
        time -= GST_SECONDS_PER_DAY
        days++
    var/day = moment["day"] - 1 + days
    return list("year" = moment["year"] + round(day / GST_DAYS_PER_YEAR), "day" = day % GST_DAYS_PER_YEAR + 1, "time" = time)

/proc/GalacticTimeText()
    return ClockText(GalacticMoment())

/proc/DateText(list/moment)
    return "Day [moment["day"]] [moment["year"]]"

/proc/ClockText(list/moment)
    var/minutes = round(moment["time"] / GST_SECONDS_PER_MINUTE)
    return "[DateText(moment)]  [TwoDigits(round(minutes / GST_MINUTES_PER_HOUR))]:[TwoDigits(minutes % GST_MINUTES_PER_HOUR)] GST"
/proc/TwoDigits(number)
    return number < 10 ? "0[number]" : "[number]"

// A game minute lasts 1.2 real seconds, so seconds would only be a blur.
/proc/RunClock()
    while(1)
        var/time_text = GalacticTimeText()
        for(var/client/viewer)
            if(viewer.status_ready)
                viewer << output(list2params(list(time_text)), "statusbrowser:setClock")
        sleep(10)
