// Names of ship pieces from before 30 December 2026. They only keep maps working that still use
// them: each one turns into its new piece when the game starts. Included by Ship.dm. When no map
// uses them any more, delete this file and its #include at the end of Ship.dm.

/turf/wall/ship
    // The piece it is today.
    var/today

/turf/wall/ship/New()
    if(today || type == /turf/wall/ship)
        var/new_type = today || /turf/wall/ship/pillar_left/one
        new new_type(src)
        return
    ..()

/turf/wall/ship/right
    icon_state = "pillar_right_cc"
    today = /turf/wall/ship/pillar_right/one

/turf/wall/ship/large
    icon_state = "pillar_left_cs"
    today = /turf/wall/ship/pillar_left/upper
/turf/wall/ship/large/left_upper
/turf/wall/ship/large/left_lower
    icon_state = "pillar_left_sc"
    today = /turf/wall/ship/pillar_left/lower
/turf/wall/ship/large/right_upper
    icon_state = "pillar_right_cs"
    today = /turf/wall/ship/pillar_right/upper
/turf/wall/ship/large/right_lower
    icon_state = "pillar_right_sc"
    today = /turf/wall/ship/pillar_right/lower

/turf/wall/ship/above
    icon_state = "ceiling_center"
    today = /turf/wall/ship/ceiling
/turf/wall/ship/above/north
/turf/wall/ship/above/east
/turf/wall/ship/above/west
/turf/wall/ship/above/east_west
/turf/wall/ship/above/north_east
/turf/wall/ship/above/north_west
/turf/wall/ship/above/north_east_west

// Corners that were placed by hand stay corners.
/obj/ship/seat/sofa/corner
    dir = SOUTHEAST
/obj/ship/seat/sofa/corner/southwest
    dir = SOUTHWEST
/obj/ship/seat/sofa/corner/northeast
    dir = NORTHEAST
/obj/ship/seat/sofa/corner/northwest
    dir = NORTHWEST
