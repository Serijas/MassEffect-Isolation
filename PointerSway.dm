// The reticle sways while the player walks, and jumps with the recoil. Included by CombatHud.dm.
//
// Walking with a gun in the hand slowly pushes the drawn reticle away from the real mouse, in
// the direction of the steps, and it glides back afterwards. Whoever shoots on the move has to
// counter it with the mouse, like recoil (Serijas). Nothing can move the real mouse from here,
// so the picture of the pointer is drawn beside it. That way it still follows the hand at once.
//
// A gun with a recoil kicks the reticle that many pixels towards the tile behind the player,
// opposite to where they face (Serijas), and it glides back. That comes on top of the walking.
//
// Shots, clicks on parts of a body and hovering them go by the reticle, see MousePlace().
// Facing someone goes by the place without the sway, see HandPlace(), and the menus and the
// panels by the real mouse.

// How far it goes, in pixels on the screen, and how long there and back in tenths of a second.
#define SWAY_REACH 12
#define SWAY_TIME 5
// How long it needs back from the recoil. Shorter than the 10 between two shots of a Katana.
#define KICK_TIME 5
// The most of both together. The widest reticle and SWAY_ROOM need the space, see below.
#define SWAY_MOST 82
// Up to here the pictures from Tools\draw_combat.py have the space themselves. Beyond, the click
// point moves this far out of the middle, away from the reticle, see ReticlePicture().
#define SWAY_SMALL 32
#define SWAY_ROOM 54
// It also swings this far to both sides, once in SWAY_SWING tenths of a second.
#define SWAY_ASIDE 2
#define SWAY_SWING 14
// Drawn at every second pixel, or there would be too many pictures.
#define SWAY_GRID 2
// How often to ask how large the map is drawn, in tenths of a second.
#define ZOOM_KEEPS 50

/client
    // Where the reticle is drawn beside the real mouse, in pixels on the screen.
    var/tmp/sway_x = 0
    var/tmp/sway_y = 0
    // The same before it is put on the grid and swings.
    var/tmp/sway_far_x = 0
    var/tmp/sway_far_y = 0
    var/tmp/kick_x = 0
    var/tmp/kick_y = 0
    // How far the last one went.
    var/tmp/kick_reach = 0
    var/tmp/sway_direction = 0
    var/tmp/sway_until = 0
    var/tmp/is_swaying = 0
    // Pixels on the screen for each pixel of the map.
    var/tmp/map_zoom = 1
    var/tmp/next_zoom_check = 0

// Called by every step.
/client/proc/Sway(direction, time)
    sway_direction = direction
    // The next step comes a moment later.
    sway_until = world.time + time + 1
    KeepSwaying()

// Called after every shot with the recoil of the gun. The shot itself has already left.
/client/proc/Kick(facing, reach)
    if(!reach || reticle_size < 0)
        return
    kick_x = !!(facing & WEST) - !!(facing & EAST)
    kick_y = !!(facing & SOUTH) - !!(facing & NORTH)
    reach /= (kick_x && kick_y) ? sqrt(2) : 1
    kick_x *= reach
    kick_y *= reach
    kick_reach = max(abs(kick_x), abs(kick_y))
    // At once, not only with the next picture of the loop.
    DrawSway()
    KeepSwaying()

/client/proc/KeepSwaying()
    if(is_swaying || reticle_size < 0)
        return
    is_swaying = 1
    spawn(0)
        do
            sleep(world.tick_lag)
        while(SwayOnce())
        is_swaying = 0

// Returns 0 when it is back at the mouse.
/client/proc/SwayOnce()
    if(reticle_size < 0)
        // No gun, a menu or typing.
        sway_x = 0
        sway_y = 0
        sway_far_x = 0
        sway_far_y = 0
        kick_x = 0
        kick_y = 0
        return 0
    CheckZoom()
    var/goal_x = 0
    var/goal_y = 0
    var/is_walking = world.time < sway_until
    if(is_walking)
        goal_x = !!(sway_direction & EAST) - !!(sway_direction & WEST)
        goal_y = !!(sway_direction & NORTH) - !!(sway_direction & SOUTH)
        // As far on the diagonals as on the others.
        var/reach = SWAY_REACH / (goal_x && goal_y ? sqrt(2) : 1)
        goal_x *= reach
        goal_y *= reach
    var/away_x = goal_x - sway_far_x
    var/away_y = goal_y - sway_far_y
    var/away = sqrt(away_x ** 2 + away_y ** 2)
    var/most = SWAY_REACH / SWAY_TIME * world.tick_lag
    var/share = away > most ? most / away : 1
    sway_far_x += away_x * share
    sway_far_y += away_y * share
    // Back from the recoil, always with the same speed.
    var/furthest = max(abs(kick_x), abs(kick_y))
    var/left = max(0, furthest - kick_reach / KICK_TIME * world.tick_lag)
    // Without tiny rests from the division.
    left = left < 0.1 ? 0 : left
    kick_x *= furthest ? left / furthest : 0
    kick_y *= furthest ? left / furthest : 0
    DrawSway()
    return is_walking || sway_far_x || sway_far_y || left

/client/proc/DrawSway()
    // The further it is out, the more it swings, across the way it went.
    var/swing = sin(world.time * 360 / SWAY_SWING) * SWAY_ASIDE / SWAY_REACH
    var/new_x = sway_far_x + sway_far_y * swing + kick_x
    var/new_y = sway_far_y - sway_far_x * swing + kick_y
    var/share = min(1, SWAY_MOST / max(1, sqrt(new_x ** 2 + new_y ** 2)))
    new_x = round(new_x * share, SWAY_GRID)
    new_y = round(new_y * share, SWAY_GRID)
    if(new_x != sway_x || new_y != sway_y)
        sway_x = new_x
        sway_y = new_y
        ShowReticle()
        // The hand is still, but what is below the reticle changes.
        var/mob/player/player = mob
        if(istype(player))
            player.UpdateAim()
            UpdateHover()

// The pointer keeps its size on the screen, while the map grows with the window.
/client/proc/CheckZoom()
    if(world.time < next_zoom_check)
        return
    next_zoom_check = world.time + ZOOM_KEEPS
    spawn(0)
        var/list/pixels = splittext(winget(src, "mapwindow.map", "view-size"), "x")
        var/list/tiles = splittext("[view]", "x")
        var/across = tiles.len > 1 ? text2num(tiles[1]) : view * 2 + 1
        if(pixels.len == 2 && text2num(pixels[1]) > 0 && across)
            map_zoom = text2num(pixels[1]) / (across * world.icon_size)
            ShowHeldReticle()

// The place on the map below the reticle in pixels, or null.
/client/proc/MousePlace()
    var/list/place = HandPlace()
    if(place && reticle_size >= 0)
        place[1] += sway_x / map_zoom
        place[2] += sway_y / map_zoom
    return place
