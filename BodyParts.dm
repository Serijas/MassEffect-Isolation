// Which part of a body is below the mouse. Included by Combat.dm.
//
// Clicking a part of someone with a gun in the hand aims at that part from then on, like a
// click on the figure in the inventory panel, and the same shot already goes there (Serijas).
// A click beside the drawn body, or on a part that is gone, keeps the part from before.
//
// BodyParts.dmi has the same states, size and directions as Bodies.dmi, but every pixel has
// the color of its part. Left and right are those of the person. Bodies.dmi says where the body itself is, so small
// changes to the bodies need no new map. After large ones, run Tools\make_body_parts.py or
// paint BodyParts.dmi by hand.
//
// Standing sideways protects nothing (Serijas). There are three strips next to each other: the
// arm on the side the person looks to is the one farther from the viewer, then come chest and
// stomach, and the arm at the back is the nearer one. Below that are two strips for the legs.
// The outer ones go on SIDE_REACH pixels beyond the drawn body, so they are easy to hit.

// Dream Maker can put this file before the others in ME5.dme, so it asks for what it needs.
#include "Vision.dm"
#include "Combat.dm"

// A click may be this many pixels beside the body.
#define PART_NEAR 2
#define SIDE_REACH 16

/proc/PartColors()
    var/static/list/colors = list(
        "#ff0000" = "head",
        "#00ff00" = "torso",
        "#0000ff" = "stomach",
        "#ffff00" = "left_arm",
        "#ff00ff" = "right_arm",
        "#00ffff" = "left_leg",
        "#ffffff" = "right_leg")
    return colors

// Where the mouse is, as the player sees it: list(x, y) in pixels from the middle of the
// person's tile and from its lower edge. Null if it was never on the map. With by_hand, the
// sway of the reticle does not count.
/mob/player/proc/MouseBeside(mob/player/person, by_hand = 0)
    var/list/place = by_hand && client ? client.HandPlace() : MouseOnMap()
    if(!place)
        return null
    var/size = world.icon_size
    var/list/own_glide = GlideLeft()
    var/list/glide = person.GlideLeft()
    return list(place[1] + own_glide[1] - glide[1] - (person.x - 0.5) * size, place[2] + own_glide[2] - glide[2] - (person.y - 1) * size)

// The part at this place, given like the result of MouseBeside(), or null. With only_drawn,
// the strips beside the drawn body do not count.
/mob/player/proc/PartAt(across, up, only_drawn = 0)
    // Nothing of a body is drawn further out, also when it lies or leans.
    if(abs(across) > 128 || up < -64 || up > 192)
        return null
    // Back to the picture before ShowOffset() moved, turned and squashed it around its middle.
    var/matrix/shape = transform
    shape = ~shape
    var/from_x = across - 0.5
    var/middle = BODY_HEIGHT / 2 + HigherMiddle()
    var/from_y = up - 0.5 - middle
    var/picture_x = round(shape.a * from_x + shape.b * from_y + shape.c + world.icon_size / 2 + 0.5, 1)
    var/picture_y = round(shape.d * from_x + shape.e * from_y + shape.f + middle + 0.5, 1)
    // A body of another height or width shows the same parts in other rows and columns.
    picture_y = DrawnRow(icon_state, body_height, picture_y)
    picture_x = DrawnColumn(icon_state, body_width, dir, picture_x, picture_y)
    . = PartOfPicture(icon_state, dir, picture_x, picture_y)
    if(.)
        return
    // The strips beside the body come before the two pixels of space around it.
    if(!only_drawn && (dir & (EAST | WEST)))
        var/part = PartOfPicture(icon_state, dir, picture_x, picture_y, 1)
        if(part && findtext(part, "_"))
            for(var/far in 1 to SIDE_REACH)
                if(PartOfPicture(icon_state, dir, picture_x - far, picture_y) || PartOfPicture(icon_state, dir, picture_x + far, picture_y))
                    return part
    for(var/list/off in list(list(-1, 0), list(1, 0), list(0, -1), list(0, 1), list(-PART_NEAR, 0), list(PART_NEAR, 0), list(0, -PART_NEAR), list(0, PART_NEAR)))
        . = PartOfPicture(icon_state, dir, picture_x + off[1], picture_y + off[2])
        if(.)
            return

// Where a shot at an arm or leg lands on someone seen from the side, in pixels to the right of
// the middle. The height is counted from the feet.
/proc/SideAside(state, direction, zone, height, width = 0)
    var/static/list/found = list()
    var/id = "[state] [direction] [zone] [height] [width]"
    if(isnull(found[id]))
        var/total = 0
        var/count = 0
        var/closest
        for(var/shown in 1 to world.icon_size)
            // A thinner or thicker body shows the same part in other columns.
            var/column = DrawnColumn(state, width, direction, shown, height)
            if(PartOfPicture(state, direction, column, height, 1) != zone)
                continue
            var/aside = shown - world.icon_size / 2
            if(isnull(closest) || abs(aside) < abs(closest))
                closest = aside
            if(PartOfPicture(state, direction, column, height))
                total += aside
                count++
        // In the middle of what is drawn of it, or else as close to the body as it can be.
        found[id] = count ? round(total / count, 1) : (closest || 0)
    return found[id]

// Counted from the lower left corner, which is 1, 1. Null beside the body, unless also_beside.
/proc/PartOfPicture(state, direction, picture_x, picture_y, also_beside = 0)
    var/static/icon/bodies = new('Bodies.dmi')
    var/static/icon/parts = new('BodyParts.dmi')
    if(picture_x < 1 || picture_x > world.icon_size || picture_y < 1 || picture_y > BODY_HEIGHT)
        return null
    if(!also_beside && !bodies.GetPixel(picture_x, picture_y, state, direction))
        return null
    var/list/colors = PartColors()
    var/color = parts.GetPixel(picture_x, picture_y, state, direction)
    return color ? colors[copytext(lowertext(color), 1, 8)] : null

// Called by a click with a gun in the hand, before the shot. While the button is held, the
// part stays the same.
/mob/player/proc/AimAtClickedPart()
    var/part = PartBelowMouse()
    if(part && part != aim_zone)
        SetAimZone(part)

// The part a click would aim at, or null.
/mob/player/proc/PartBelowMouse()
    var/mob/player/person = PersonBelowMouse()
    if(!person)
        return null
    var/list/beside = MouseBeside(person)
    var/part = person.PartAt(beside[1], beside[2])
    return part && !person.IsLost(part) ? part : null
