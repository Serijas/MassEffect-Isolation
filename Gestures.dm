// Body movements for ready-made emotes. Included by Chat.dm.
//
// The final picture adds up three things, each kept apart from the others:
//   shuffle  where the player placed the character within the tile
//   sway     the ongoing stagger
//   gesture  one short movement, such as a nod
// So a gesture always ends exactly where the character was leaning before.

// Seconds times ten before the next ready-made emote.
#define QUICK_EMOTE_PAUSE 8

/mob/player
    var/tmp/is_gesturing = 0
    var/tmp/gesture_x = 0
    var/tmp/gesture_y = 0
    // 1 is full height. Less lowers the head while the feet stay in place.
    var/tmp/gesture_height = 1
    var/tmp/sway_x = 0
    var/tmp/sway_y = 0
    // Each stagger gets a new number; 0 means steady. Old loops notice and stop.
    var/tmp/stagger_id = 0
    var/tmp/last_stagger_id = 0
    var/tmp/next_quick_emote = 0

// With a time, the character glides to the new place instead of jumping there.
/mob/player/proc/ShowOffset(time = 0)
    // Scaling happens around the middle of the 128 pixel tall picture.
    var/lowered = (1 - gesture_height) * 64
    var/offset_x = shuffle_x + round(sway_x, 1) + gesture_x + cover_x
    var/offset_y = shuffle_y + round(sway_y, 1) + gesture_y - lowered + cover_y
    var/matrix/shape = matrix(1, 0, offset_x, 0, gesture_height, offset_y)
    if(IsFlat())
        shape = LyingShape()
    FitShape(shape)
    ShowLying()
    if(time)
        animate(src, transform = shape, time = time)
    else
        transform = shape
    RenewFadedCopies()

// ---- Lying on the floor, with the four pictures of someone who stands (Serijas).
//   facing south   on the back, the head to the north: the front, not turned
//   facing north   face down, the head to the south: the back, turned around
//   facing east and west   the side, turned by 90 degrees, the head to that side
// The first two are squashed and darker, or they would look like standing.
// Someone who crawls has the head where they go, so for them north is not turned and
// south is. Whoever goes down while crawling stays like that.

#define LYING_HEIGHT 0.85
#define LYING_BRIGHTNESS 0.8

/mob/player/proc/LyingShape()
    var/matrix/shape = matrix()
    if(dir == NORTH || dir == SOUTH)
        var/side = IsHeadDown() ? -1 : 1
        shape.Scale(side, side * LYING_HEIGHT)
        shape.Translate(0, -32)
    else
        shape.Turn((dir & WEST) ? -90 : 90)
        shape.Translate(0, -40)
    return shape

// Is the picture upside down? Only for north and south.
/mob/player/proc/IsHeadDown()
    var/is_crawling = IsDown() ? fell_prone : IsProne()
    return is_crawling ? dir == SOUTH : dir == NORTH

// Order and light. Whoever lies is below everyone who stands.
/mob/player/proc/ShowLying()
    layer = BodyLayer()
    var/is_dark = IsFlat() && (dir == NORTH || dir == SOUTH)
    var/shade = filters["lying"]
    if(is_dark && !shade)
        filters += filter(type = "color", color = rgb(255 * LYING_BRIGHTNESS, 255 * LYING_BRIGHTNESS, 255 * LYING_BRIGHTNESS), name = "lying")
    else if(shade && !is_dark)
        filters -= shade

/mob/player/proc/BodyLayer()
    return DepthLayer(y) - (IsFlat() ? 1 : 0)

// From standing to lying. Ends exactly where ShowOffset() puts someone who lies.
/mob/player/proc/TipOver()
    ShowLying()
    transform = matrix()
    var/matrix/shape
    if(dir != NORTH && dir != SOUTH)
        // To the side over the feet.
        var/is_first = 1
        for(var/angle in list(12, 40, 90))
            shape = matrix()
            shape.Turn((dir & WEST) ? -angle : angle)
            shape.Translate(0, -40 * (1 - cos(angle)))
            FitShape(shape)
            if(is_first)
                animate(src, transform = shape, time = 1.5)
            else
                animate(transform = shape, time = 1.5)
            is_first = 0
    else if(IsHeadDown())
        // Towards the viewer: flat for a moment, then upside down.
        shape = matrix()
        shape.Scale(1, 0.1)
        shape.Translate(0, -58)
        FitShape(shape)
        animate(src, transform = shape, time = 2.5, easing = QUAD_EASING | EASE_IN)
        shape = matrix()
        shape.Scale(-1, -0.1)
        shape.Translate(0, -58)
        FitShape(shape)
        animate(transform = shape, time = 0)
        animate(transform = FitShape(LyingShape()), time = 2)
    else
        // Away from the viewer.
        animate(src, transform = FitShape(LyingShape()), time = 4, easing = QUAD_EASING | EASE_IN)
    RenewFadedCopies()

/mob/player/proc/RenewFadedCopies()
    // Everyone who sees a faded copy of this character needs a new one.
    for(var/client/viewer)
        if(viewer.faded_people && viewer.faded_people[src])
            viewer.UpdateSightOf(src)

/mob/player/proc/SetGesture(new_x = 0, new_y = 0, new_height = 1)
    gesture_x = new_x
    gesture_y = new_y
    gesture_height = new_height
    ShowOffset()

/mob/player/proc/StartGesture(gesture)
    if(is_gesturing)
        return
    is_gesturing = 1
    spawn(0)
        switch(gesture)
            if("twitch")
                Twitch()
            if("shiver")
                Shiver()
            if("flinch")
                Flinch()
            if("double")
                DoubleOver()
            if("nod")
                Nod()
            if("nodnod")
                Nod()
                sleep(world.tick_lag * 2)
                Nod()
        SetGesture()
        is_gesturing = 0

// About half a second of small, uneven jerks.
/mob/player/proc/Twitch()
    for(var/i in 1 to 7)
        SetGesture(rand(-2, 2), rand(-1, 1))
        sleep(pick(world.tick_lag, world.tick_lag, world.tick_lag * 3))

// Bursts of fast vibration with moments of calm in between.
/mob/player/proc/Shiver()
    for(var/burst in 1 to 3)
        var/side = pick(-1, 1)
        for(var/i in 1 to rand(8, 13))
            SetGesture(side)
            side = -side
            sleep(world.tick_lag)
        SetGesture()
        sleep(rand(4, 7))

// One quick jerk away from whatever is in front, then slowly back.
/mob/player/proc/Flinch()
    var/back = rand(5, 7)
    var/aside = rand(-4, 4)
    var/jerk_x = aside
    var/jerk_y = aside
    switch(dir)
        if(NORTH)
            jerk_y = -back
        if(SOUTH)
            jerk_y = back
        if(EAST)
            jerk_x = -back
        if(WEST)
            jerk_x = back
    SetGesture(round(jerk_x * 0.6, 1), round(jerk_y * 0.6, 1))
    sleep(world.tick_lag)
    SetGesture(jerk_x, jerk_y)
    sleep(3)
    for(var/part in list(0.75, 0.5, 0.3, 0.15))
        SetGesture(round(jerk_x * part, 1), round(jerk_y * part, 1))
        sleep(world.tick_lag * 2)

/mob/player/proc/Nod()
    for(var/height in list(0.985, 0.97, 0.96, 0.96, 0.97, 0.985, 1))
        SetGesture(0, 0, height)
        sleep(world.tick_lag)

// Bent over in pain for about two seconds. A draft without a picture of its own.
/mob/player/proc/DoubleOver()
    for(var/height in list(0.95, 0.9, 0.86))
        SetGesture(0, 0, height)
        sleep(world.tick_lag)
    for(var/i in 1 to 8)
        SetGesture(rand(-1, 1), 0, 0.84 + rand(0, 2) / 100)
        sleep(2)
    for(var/height in list(0.9, 0.95))
        SetGesture(0, 0, height)
        sleep(world.tick_lag * 2)

// ---- Staggering goes on until the player types "stand"

/mob/player/proc/StartStaggering()
    if(stagger_id)
        return
    var/my_id = ++last_stagger_id
    stagger_id = my_id
    spawn(0)
        var/phase = pick(0, 180)
        while(stagger_id == my_id)
            // Never quite the same rhythm or width twice.
            phase += rand(5, 14)
            sway_x = sin(phase) * (5 + sin(phase * 0.37) * 2)
            sway_y = sin(phase * 2)
            ShowOffset()
            sleep(world.tick_lag * 2)

/mob/player/proc/StopStaggering()
    stagger_id = 0
    sway_x = 0
    sway_y = 0
    ShowOffset()

// End a stagger and step back into the middle of the tile, without a jump.
/mob/player/proc/StandStraight()
    stagger_id = 0
    if(is_gesturing)
        StopStaggering()
        ResetShuffle()
        return
    is_gesturing = 1
    spawn(0)
        for(var/i in 1 to 5)
            sway_x *= 0.6
            sway_y *= 0.6
            shuffle_x = round(shuffle_x * 0.6, 1)
            shuffle_y = round(shuffle_y * 0.6, 1)
            ShowOffset()
            sleep(world.tick_lag * 2)
        shuffle_x = 0
        shuffle_y = 0
        sway_x = 0
        sway_y = 0
        is_gesturing = 0
        ShowOffset()
