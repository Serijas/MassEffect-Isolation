// Where the player's view is. Included by CombatHud.dm.
//
// With a gun in the hand, the view slides from the character towards the mouse, the further
// out the mouse is, the further it goes. It stops while the whole character is still clear of
// the vignette, which darkens the outermost tile (Serijas), so players reach much further and
// never lose themselves. People are two tiles tall, so downwards it stops one tile earlier.
// Holstering lets it slide back. A menu or typing holds it still.
//
// Leaning around a wall moves the eye itself to the tile beside it. The view then slides over.
//
// Only the picture moves. What the player sees is still worked out from the character, so
// nobody can scroll into a room they cannot look into. The goal goes by the place of the mouse
// on the screen and not on the map, so a mouse that lies still always comes to rest.

#define MOUSE_FLOOR_PLANE -90

// How far out the mouse is, in percent from the middle of the screen to its edge: up to the
// first one the view stays on the character, from the second one on it is as far out as it goes.
#define VIEW_STILL 25
#define VIEW_FULL 90
// Percent of the rest of the way for each tick, so it starts at once and settles softly.
#define VIEW_EASE 20
// Pixels for each tick at most: turning around must not make anyone dizzy.
#define VIEW_FASTEST 32

// BYOND sends nothing about the mouse where nothing is drawn, such as closed rooms and the
// space beside the map. This lies black below everything, so the view and the aim go on there.
/obj/effect/hud/mouse_floor
    name = " "
    icon = 'Floor.dmi'
    icon_state = "testfloor"
    color = "#000000"
    plane = MOUSE_FLOOR_PLANE
    mouse_opacity = 2
    screen_loc = "WEST,SOUTH to EAST,NORTH"

/client
    // Where the view leans around a corner to, or null.
    var/tmp/turf/peek_place
    // From the eye to the middle of the screen, in pixels.
    var/tmp/view_x = 0
    var/tmp/view_y = 0
    var/tmp/is_view_moving = 0

// The width and height of the game screen in tiles.
/client/proc/ViewTiles()
    var/list/tiles = splittext("[view]", "x")
    if(tiles.len > 1)
        return list(text2num(tiles[1]), text2num(tiles[2]))
    return list(view * 2 + 1, view * 2 + 1)

/client/proc/SetView(new_x, new_y)
    view_x = new_x
    view_y = new_y
    pixel_x = new_x
    pixel_y = new_y
    ShiftGrain()

/client/proc/ResetView()
    peek_place = null
    eye = mob
    perspective = MOB_PERSPECTIVE
    SetView(0, 0)

// The film grain repeats every 256 pixels, so jumping along with the view by that much is
// never seen, and it covers the screen however far the view goes.
/client/proc/ShiftGrain()
    var/place_x = round(view_x / 256, 1) * 256
    var/place_y = round(view_y / 256, 1) * 256
    for(var/image/picture in grain_pictures)
        if(picture.pixel_x != place_x || picture.pixel_y != place_y)
            picture.pixel_x = place_x
            picture.pixel_y = place_y

// Where the view should be, as list(x, y) like view_x and view_y.
/client/proc/ViewGoal(mob/player/player)
    if(isnull(mouse_x) || !player.HoldsGun())
        return list(0, 0)
    if(context_entries || is_typing)
        return list(view_x, view_y)
    var/list/tiles = ViewTiles()
    var/size = world.icon_size
    // The mouse from the middle of the screen, 100 is the edge.
    var/across = (mouse_x / (tiles[1] * size) - 0.5) * 200
    var/up = (mouse_y / (tiles[2] * size) - 0.5) * 200
    var/out = max(abs(across), abs(up))
    if(out <= VIEW_STILL)
        return list(0, 0)
    var/share = min(1, (out - VIEW_STILL) / (VIEW_FULL - VIEW_STILL))
    // So far away the character is beside the vignette, see Vision.dm.
    var/most_x = (tiles[1] - 3) / 2 * size
    var/most_y = (tiles[2] - 3) / 2 * size
    // Each gun has its own range (Serijas). It ends beside the vignette, too.
    var/far = player.weapon.view_reach * size
    var/scroll_x = across / out * share * max(0, far - most_x)
    var/scroll_y = up / out * share * max(0, far - most_y)
    // Through the scope of a sniper rifle, the character leaves the screen.
    if(far > most_x * 2)
        return list(round(scroll_x, 1), round(scroll_y, 1))
    // Leaning around a wall, the eye is already beside the character.
    var/lean_x = peek_place ? (peek_place.x - player.x) * size : 0
    var/lean_y = peek_place ? (peek_place.y - player.y) * size : 0
    // In cover the body is drawn up to half a tile further that way, and has to stay clear too.
    var/goal_x = max(-most_x - lean_x + max(0, player.cover_x), min(most_x - lean_x + min(0, player.cover_x), scroll_x))
    var/goal_y = max(size - most_y - lean_y + max(0, player.cover_y), min(most_y - lean_y + min(0, player.cover_y), scroll_y))
    return list(round(goal_x, 1), round(goal_y, 1))

// Call this whenever the goal may have changed.
/client/proc/KeepViewMoving()
    if(is_view_moving)
        return
    is_view_moving = 1
    spawn(0)
        while(MoveViewOnce())
            sleep(world.tick_lag)
        is_view_moving = 0

// Returns 0 when it has arrived.
/client/proc/MoveViewOnce()
    var/mob/player/player = mob
    if(!combat_hud || !istype(player))
        return 0
    var/list/goal = ViewGoal(player)
    var/away_x = goal[1] - view_x
    var/away_y = goal[2] - view_y
    if(!away_x && !away_y)
        return 0
    var/away = sqrt(away_x ** 2 + away_y ** 2)
    var/way = min(VIEW_FASTEST, max(2, away * VIEW_EASE / 100))
    if(away <= way)
        SetView(goal[1], goal[2])
    else
        SetView(view_x + round(away_x * way / away, 1), view_y + round(away_y * way / away, 1))
    // The hand is still, but what is below the reticle changes.
    player.UpdateAim()
    UpdateHover()
    return 1

// Is the middle of this tile on the screen now?
/client/proc/ShowsTile(turf/tile)
    var/turf/center = TurfOf(eye)
    if(!center || center.z != tile.z)
        return 0
    var/list/tiles = ViewTiles()
    var/size = world.icon_size
    return abs((tile.x - center.x) * size - view_x) <= tiles[1] * size / 2 && abs((tile.y - center.y) * size - view_y) <= tiles[2] * size / 2

// ---- Leaning around a wall: the view slides over there, and sees what is behind it.

/client/proc/UpdatePeekView()
    var/mob/player/player = mob
    var/turf/new_place = istype(player) && player.is_peeking && player.peek_side ? get_step(player, player.peek_side) : null
    if(new_place == peek_place)
        return
    var/turf/old_place = peek_place || TurfOf(player)
    var/turf/now = new_place || TurfOf(player)
    peek_place = new_place
    eye = new_place || mob
    perspective = new_place ? EYE_PERSPECTIVE : MOB_PERSPECTIVE
    if(!old_place || !now || get_dist(old_place, now) > 2)
        SetView(0, 0)
    else
        // The eye jumps, but the picture stays where it is and slides from there.
        SetView(view_x + (old_place.x - now.x) * world.icon_size, view_y + (old_place.y - now.y) * world.icon_size)
    KeepViewMoving()
