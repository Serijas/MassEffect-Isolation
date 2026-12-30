// Facing someone with the mouse. Included by Combat.dm.
//
// With a gun in the hand and the mouse on someone alive, the character faces that person,
// whichever way they walk (Serijas). So they can strafe and walk backwards without losing
// them out of sight. Without a gun, or with the mouse on nobody, walking turns them.
//
// This does not need to be precise (Serijas): around every body is an invisible box of
// AIM_BOX_WIDTH x AIM_BOX_HEIGHT pixels. It is only compared with the mouse and is no object
// on the map, so it is never in the way of a click. Shots do not use it, they still go by
// PersonBelowMouse() in Weapons.dm. The box goes by the real mouse, so the sway of the reticle
// in PointerSway.dm never loses anyone. BodyParts.dm finds the part of a body.

#define AIM_BOX_WIDTH 64
#define AIM_BOX_HEIGHT 128
// Tenths of a second that someone is still faced after the mouse has slipped off them.
#define AIM_KEEPS 5
// Degrees between the person and the way the character faces, before the character turns.
// More than 45, so nobody turns to and fro around a diagonal.
#define AIM_TURNS_FROM 55

/mob/player
    var/tmp/mob/player/aim_target
    var/tmp/aim_kept_until = 0
    var/tmp/next_aim_check = 0
    // The last step in pixels, and when and how long the picture glides along it.
    var/tmp/glide_x = 0
    var/tmp/glide_y = 0
    var/tmp/glide_start = 0
    var/tmp/glide_time = 0

/mob/player/proc/MouseOnMap()
    return client ? client.MousePlace() : null

// Ctrl turns by hand, and in cover the cover or the peeking decides. Whoever was just thrown
// back by a shotgun looks where they landed for a moment, see ThrowBack() in Weapons.dm.
/mob/player/proc/MayFaceTarget()
    if(cover_dir || !HoldsGun() || world.time < thrown_until)
        return 0
    return !client || (!client.is_turning && !client.context_entries)

/mob/player/proc/FindAimTarget()
    if(!MayFaceTarget())
        aim_target = null
        return
    var/mob/player/person = PersonInAimBox()
    if(person)
        aim_target = person
        aim_kept_until = world.time + AIM_KEEPS
    else if(aim_target && (world.time > aim_kept_until || !IsAimable(aim_target)))
        aim_target = null

// Someone who is knocked out is still alive.
/mob/player/proc/IsAimable(mob/player/person)
    return person != src && !person.is_ghosting && !person.IsDead() && CanSee(person)

// Whose box is below the mouse. Of several, the one with the middle closest to it.
/mob/player/proc/PersonInAimBox()
    if(!MouseOnMap())
        return null
    var/mob/player/best
    var/least = 0
    for(var/mob/player/person in range(SIGHT_RANGE, src))
        var/list/beside = MouseBeside(person, 1)
        // From the middle of the box to the mouse.
        var/across = beside[1] - person.shuffle_x - person.cover_x
        var/up = beside[2] - person.shuffle_y - person.cover_y
        var/width = AIM_BOX_WIDTH
        var/height = AIM_BOX_HEIGHT
        if(!person.IsFlat())
            up -= AIM_BOX_HEIGHT / 2
        else if(person.dir == NORTH || person.dir == SOUTH)
            // Where LyingShape() puts the picture.
            up -= AIM_BOX_HEIGHT / 2 - 32
        else
            up -= AIM_BOX_HEIGHT / 2 - 40
            width = AIM_BOX_HEIGHT
            height = AIM_BOX_WIDTH
        if(abs(across) > width / 2 || abs(up) > height / 2)
            continue
        var/distance = across ** 2 + up ** 2
        if((best && distance >= least) || !IsAimable(person))
            continue
        best = person
        least = distance
    return best

// The way to face now, or 0 if nobody is aimed at. Stays as it is while that is good enough.
/mob/player/proc/AimFacing(current)
    if(!aim_target)
        return 0
    if(aim_target.x == x && aim_target.y == y)
        return current
    var/angle = AngleTo(aim_target.x - x, aim_target.y - y)
    return AngleBetween(angle, DirectionAngle(current)) <= AIM_TURNS_FROM ? current : AngleDirection(angle)

// Called by CombatTick(), because the person moves too, and when the mouse moves.
/mob/player/proc/FaceAimTarget()
    FindAimTarget()
    var/facing = AimFacing(dir)
    if(facing && facing != dir)
        dir = facing
        SightChanged()

// The mouse can move many times within one tick, once is enough.
/mob/player/proc/MouseMoved()
    if(world.time < next_aim_check)
        return
    next_aim_check = world.time + world.tick_lag
    FaceAimTarget()
    if(client)
        client.UpdateHover()

// ---- In the game a step is done at once, but the picture needs the whole time of the step.
// Without this, the mouse would be up to a tile beside the person it is on.

/mob/player/proc/NoteGlide(turf/start, time)
    var/is_step = start && start.z == z && get_dist(start, src) == 1
    glide_x = is_step ? (start.x - x) * world.icon_size : 0
    glide_y = is_step ? (start.y - y) * world.icon_size : 0
    glide_start = world.time
    glide_time = time
    if(is_step && client)
        client.Sway(get_dir(start, src), time)

// How far the picture still is from its tile: list(x, y) in pixels.
/mob/player/proc/GlideLeft()
    var/left = glide_time ? 1 - (world.time - glide_start) / glide_time : 0
    if(left <= 0)
        return list(0, 0)
    return list(round(glide_x * left, 1), round(glide_y * left, 1))
