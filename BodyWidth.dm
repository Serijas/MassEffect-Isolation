// How wide a character is (Serijas, 27 December). Included by Bodies.dm.
//
// Like the height in BodyHeight.dm, nothing is scaled. From the front and from behind, one
// line on each side runs from the shoulder through hip, knee and foot. A thicker body
// repeats the pixels on that line and a thinner one leaves them out, and everything beside
// the line moves out or in by that one pixel. From the side there is one line through the
// chest, and whatever is in front of it moves. Heads keep their width.
//
// The width is only what it looks like: health and the chance to be hit stay the same.
//
// -1 is thinner, 0 as drawn, 1 thicker.
#define WIDTH_STEPS 1

// The lines of each body as "row:column": from this row down, the line is in this column.
// Both are counted from the top left corner of the picture like in Aseprite: the first is 0.
// "south" and "north" have the line on the left and then the one on the right, "side" the
// one for looking to the right, which is mirrored for looking to the left. Where a shin is
// too narrow, like that of a salarian, the line runs beside it and moves it as a whole.
/proc/WidthLines(body)
    var/static/list/lines = list(
        "human_male" = list(
            "south" = list("23:23 24:25 27:26 62:24 106:21", "23:39 24:38 27:36 62:38 106:41"),
            "north" = list("21:24 23:26 68:25 79:23 90:22", "21:38 23:37 40:36 68:37 81:40"),
            "side" = list("24:38")),
        "human_female" = list(
            "south" = list("30:25 31:26 72:24 104:22", "30:39 35:36 68:39 79:38 104:40"),
            "north" = list("28:25 30:27 58:26 72:23 89:22", "28:37 30:36 51:34 57:36 72:39 89:40"),
            "side" = list("30:37")),
        "asari_female" = list(
            "south" = list("30:25 31:26 48:29 63:24 95:22", "30:39 35:36 48:33 56:34 62:38 95:40 118:41"),
            "north" = list("28:25 30:27 56:26 72:25 92:22", "28:37 30:36 51:34 57:36 72:37 91:40"),
            "side" = list("30:37")),
        "quarian_male" = list(
            "south" = list("25:24 28:26 55:25 90:23 110:22 122:19", "25:39 28:37 55:38 90:40 110:41 116:42 122:44"),
            "north" = list("23:25 28:26 63:25 86:23 97:22 114:21 122:23", "23:38 28:36 67:40 78:38 89:40 111:41 122:40"),
            "side" = list("26:35")),
        "quarian_female" = list(
            "south" = list("30:25 33:27 35:26 50:28 64:24 104:23 111:22 122:19", "30:38 33:36 37:35 64:38 78:39 104:40 111:41 122:44"),
            "north" = list("28:25 33:28 38:29 58:26 73:25 88:23 100:22 117:21 122:23", "28:38 33:35 38:34 59:35 76:37 79:38 92:40 112:41 122:40"),
            "side" = list("30:34")),
        "turian_male" = list(
            "south" = list("27:21 29:19 35:26 46:27 55:25 64:26 80:25 88:21 122:18 123:17", "27:42 29:44 35:37 46:36 55:38 64:37 80:38 88:42 122:45 123:46"),
            "north" = list("25:25 32:24 48:26 53:28 70:24 81:23 99:22 116:21", "25:39 32:40 43:38 53:37 59:35 72:39 84:41 100:42 117:43"),
            "side" = list("22:37")),
        "turian_female" = list(
            "south" = list("26:25 32:27 54:28 67:26 80:24 92:22 115:21 123:23 125:21", "26:38 30:37 42:36 67:38 82:40 92:42 115:43 123:41 125:39"),
            "north" = list("24:24 29:21 41:25 46:28 67:26 80:23 97:21", "24:40 29:43 38:40 42:37 54:36 67:38 84:41 97:43"),
            "side" = list("22:37")),
        "salarian_male" = list(
            "south" = list("26:27 27:26 37:27 41:28 63:25 86:24 94:23 100:27", "26:36 27:37 37:35 63:38 86:39 94:40 100:36"),
            "north" = list("24:25 27:27 39:28 63:26 76:25 83:24 88:23 105:27", "24:38 27:37 37:35 62:38 65:39 91:40 105:35"),
            "side" = list("27:37")),
        "salarian_female" = list(
            "south" = list("26:27 28:26 38:27 42:28 63:25 87:23 100:27", "26:36 28:37 38:35 63:38 87:40 100:36"),
            "north" = list("24:25 28:27 41:28 63:25 83:24 88:23 105:27", "24:38 28:36 40:35 63:38 66:39 76:38 87:39 105:35"),
            "side" = list("27:37")),
        "krogan_male" = list(
            "south" = list("25:18 33:20 44:21 77:20 119:19", "25:45 33:43 44:42 77:43 122:44"),
            "north" = list("25:18 29:19 41:20 46:23 61:20 115:21 117:19", "25:45 29:44 41:42 46:40 57:42 82:43 109:44"),
            "side" = list("47:37")),
        "krogan_female" = list(
            "south" = list("28:18 33:20 44:21 77:20 119:19", "28:45 33:43 44:42 77:43 122:44"),
            "north" = list("28:18 30:20 40:19 51:24 82:20 117:19", "28:43 51:39 61:42 77:43 105:44"),
            "side" = list("52:36")))
    // A new body works with the ones of a human until it has its own.
    return lines[body] || lines["human_male"]

/proc/CleanWidth(width)
    return isnum(width) ? max(-WIDTH_STEPS, min(round(width, 1), WIDTH_STEPS)) : 0

// The lines of a body seen from one direction. Each is list(side, list(row, column), ...).
// The side is where the pixels beside it move when the body gets thicker: 1 is right.
/proc/LinesToward(body, direction)
    var/static/list/known = list()
    var/id = "[body] [direction]"
    if(!known[id])
        var/is_side = direction == EAST || direction == WEST
        var/list/texts = WidthLines(body)[is_side ? "side" : direction == NORTH ? "north" : "south"]
        var/list/found = list()
        for(var/i in 1 to texts.len)
            var/list/line = list(is_side ? (direction == EAST ? 1 : -1) : (i == 1 ? -1 : 1))
            for(var/point in splittext(texts[i], " "))
                var/list/numbers = splittext(point, ":")
                var/column = text2num(numbers[2])
                line += list(list(text2num(numbers[1]), direction == WEST ? DRAWN_WIDTH - 1 - column : column))
            found += list(line)
        known[id] = found
    return known[id]

// Which column of the drawing is shown at this place. The place is counted from the lower
// left corner, which is 1, 1, and its row is one of the drawing.
/proc/DrawnColumn(body, width, direction, column, row)
    if(!width)
        return column
    var/from_top = DRAWN_HEIGHT - row
    for(var/list/line in LinesToward(body, direction))
        var/at = 0
        for(var/i in 2 to line.len)
            if(line[i][1] <= from_top)
                at = line[i][2] + 1
        // Beside the line, or on it if its own pixel is gone.
        var/beside = (column - at) * line[1]
        if(at && (width > 0 ? beside > 0 : beside >= 0))
            return column - line[1] * width
    return column

// One state of a picture for bodies, with all its directions, at this width.
/proc/WidenedIcon(file, state, body, width)
    var/icon/result = new
    for(var/direction in list(SOUTH, NORTH, EAST, WEST))
        var/icon/drawn = icon(file, state, direction)
        var/icon/picture = icon(drawn)
        for(var/list/line in LinesToward(body, direction))
            var/side = line[1]
            for(var/i in 2 to line.len)
                var/top = DRAWN_HEIGHT - line[i][1]
                var/bottom = i < line.len ? DRAWN_HEIGHT - line[i + 1][1] + 1 : 1
                var/column = line[i][2] + 1
                // What moves: everything beside the line, for a thicker body also the line.
                var/first = side < 0 ? 1 : width > 0 ? column : column + 1
                var/last = side > 0 ? DRAWN_WIDTH : width > 0 ? column : column - 1
                var/move = side * width
                var/icon/piece = icon(drawn)
                piece.Crop(first, bottom, last, top)
                // Its old and its new place, but never the pixel that is repeated.
                if(width > 0)
                    picture.DrawBox(null, side < 0 ? 1 : column + 1, bottom, side < 0 ? column - 1 : DRAWN_WIDTH, top)
                else
                    picture.DrawBox(null, side < 0 ? 1 : column, bottom, side < 0 ? column : DRAWN_WIDTH, top)
                picture.Blend(piece, ICON_OVERLAY, first + move, bottom)
        result.Insert(picture, "", direction)
    return result

/mob/player
    var/body_width = 0
