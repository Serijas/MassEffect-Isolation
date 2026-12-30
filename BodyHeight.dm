// How tall a character is (Serijas, 27 December). Included by Bodies.dm.
//
// Nothing is scaled, so every pixel stays sharp. A taller body repeats whole rows of its
// picture and a shorter one leaves the same rows out, in places where nobody notices. The
// feet stay on the ground. The pictures are made from Bodies.dmi while the game runs, so a
// redrawn body works at once, and so do its plates, crest, mask and tattoo.
//
// The height is only what it looks like: health and the chance to be hit stay the same.
// Clothes and everything else drawn for the 64 x 128 pixels of a body can follow it later
// with StretchedIcon().
//
// From -HEIGHT_STEPS to HEIGHT_STEPS, 0 is the body as it is drawn.
#define HEIGHT_STEPS 3
#define HEIGHT_PIXELS 2
#define DRAWN_HEIGHT 128
#define DRAWN_WIDTH 64

// The rows for each body, counted from the top of its picture like in Aseprite: the first
// one is 0. All four directions use the same rows. Each step takes the next two, so there
// must be six different ones. Keep away from the face, hands, elbows, knees, belt and feet.
/proc/HeightRows(body)
    var/static/list/rows = list(
        //                       thigh belly  shin chest  shin thigh
        "human_male"      = list(  80,   52,   96,   33,  107,   83),
        "human_female"    = list(  79,   54,   99,   43,  106,   82),
        "asari_female"    = list(  79,   51,   97,   43,  109,   82),
        "quarian_male"    = list(  79,   51,   98,   36,  106,   84),
        "quarian_female"  = list(  80,   53,  102,   44,  107,   84),
        "turian_male"     = list(  77,   57,  105,   34,  109,   83),
        "turian_female"   = list(  82,   54,  103,   35,  107,   85),
        "salarian_male"   = list(  76,   53,   97,   38,  101,   84),
        "salarian_female" = list(  81,   53,   90,   40,  102,   85),
        "krogan_male"     = list(  81,   62,   98,   50,  110,   83),
        "krogan_female"   = list(  82,   63,   98,   53,  112,   84))
    // A new body works with the ones of a human until it has its own.
    return rows[body] || rows["human_male"]

/proc/CleanHeight(height)
    return isnum(height) ? max(-HEIGHT_STEPS, min(round(height, 1), HEIGHT_STEPS)) : 0

// The rows that change at this height, counted from the bottom like BYOND does: the first
// one is 1. The lowest comes first.
/proc/ChangedRows(body, height)
    var/static/list/known = list()
    var/id = "[body] [abs(height)]"
    if(!known[id])
        var/list/rows = HeightRows(body)
        var/list/changed = list()
        for(var/i in 1 to min(abs(height) * HEIGHT_PIXELS, rows.len))
            var/row = DRAWN_HEIGHT - rows[i]
            var/place = 1
            while(place <= changed.len && changed[place] < row)
                place++
            changed.Insert(place, row)
        known[id] = changed
    return known[id]

// Where a row of the drawing is shown at this height, both counted from the bottom.
/proc/ShownRow(body, height, row)
    . = row
    for(var/changed in ChangedRows(body, height))
        if(changed < row)
            . += height > 0 ? 1 : -1

// The other way: which row of the drawing is shown there.
/proc/DrawnRow(body, height, row)
    for(var/changed in ChangedRows(body, height))
        if(height > 0 && row > changed)
            row--
        else if(height < 0 && row >= changed)
            row++
    return row

// One state of a picture for bodies, with all its directions, at this height and width.
/proc/StretchedIcon(file, state, body, height, width = 0)
    var/icon/drawn = width ? WidenedIcon(file, state, body, width) : icon(file, state)
    var/list/changed = ChangedRows(body, height)
    var/taller = height > 0
    var/icon/result
    var/first = 1
    // Piece by piece from the feet to the head.
    for(var/i in 1 to changed.len + 1)
        var/last = i > changed.len ? DRAWN_HEIGHT : taller ? changed[i] : changed[i] - 1
        if(last >= first)
            var/icon/piece = icon(drawn)
            piece.Crop(1, first, DRAWN_WIDTH, last)
            if(result)
                result.Blend(piece, ICON_OVERLAY, 1, first + (taller ? i - 1 : 1 - i))
            else
                // The rest of the picture stays empty until the other pieces are in it.
                piece.Crop(1, 1, DRAWN_WIDTH, DRAWN_HEIGHT + (taller ? changed.len : 0))
                result = piece
        // The row itself is shown again, or not at all.
        if(i <= changed.len)
            first = taller ? changed[i] : changed[i] + 1
    return result

// Bodies.dmi for this body at this height and width, with everything that belongs to the body.
/proc/BodyIcon(body, height, width)
    if(!height && !width)
        return 'Bodies.dmi'
    var/static/list/made = list()
    var/id = "[body] [height] [width]"
    if(!made[id])
        var/icon/pictures = new
        for(var/state in icon_states('Bodies.dmi'))
            if(state == body || findtext(state, "[body]_") == 1)
                pictures.Insert(StretchedIcon('Bodies.dmi', state, body, height, width), state)
        made[id] = fcopy_rsc(pictures)
    return made[id]

// ---- On a character

/mob/player
    var/body_height = 0

// How far the middle of a taller picture is above the middle of a normal one.
/mob/player/proc/HigherMiddle()
    return max(body_height, 0) * HEIGHT_PIXELS / 2

// BYOND turns and squashes a picture around its middle. This corrects a movement that was
// made for the normal height, so the feet of a taller body end up in the same place.
/mob/player/proc/FitShape(matrix/shape)
    var/higher = HigherMiddle()
    if(higher)
        shape.Translate(shape.b * higher, (shape.e - 1) * higher)
    return shape

// Where something on a body of normal height is on this one. In pixels above the middle of
// the tile, like GUN_HEIGHT.
/mob/player/proc/HeightOnBody(height)
    var/half_tile = world.icon_size / 2
    return ShownRow(icon_state, body_height, height + half_tile) - half_tile
