// The skill trees of the classes. Included by Character.dm. They are paid with skill points,
// not with Competency: every class has CLASS_POINTS for free, and more can be bought, see
// Competency.dm. Skills become final when the player joins a round. Until then, choosing
// another class gives their points back.
// Skills have no effect in the game yet. New code can ask for one with HasSkill("Overload").
// A whole tree costs 19 points.

// The skill trees. Every class has one first skill, "root", and branches that start from
// it. Each skill needs the one before it. The texts can be changed freely, but a new name
// makes saved characters forget that skill. Use every name only once in a class.
/proc/SkillTrees()
    var/static/list/trees = list(
        "Soldier" = list(
            "root" = list("Combat Training" = "You handle pistols, rifles and armor without thinking about it."),
            "branches" = list(
                "Assault" = list(
                    "Assault Rifles" = "You keep an automatic rifle on target, even while moving.",
                    "Concussive Shot" = "A blunt shot that knocks people off their feet instead of killing them.",
                    "Adrenaline Rush" = "For a few heartbeats, everything around you seems to slow down."),
                "Defense" = list(
                    "Heavy Armor" = "You wear the heavy plates as if they were light, and know how to patch them.",
                    "Fortification" = "You brace yourself, and your armor takes what would have dropped you.",
                    "Last Stand" = "When others would go down, you stay on your feet a little longer."),
                "Demolition" = list(
                    "Frag Grenades" = "You know how long to hold a grenade, and where it should land.",
                    "Breaching" = "Doors, walls and barricades: you know where a small charge is enough.",
                    "Heavy Weapons" = "Launchers and other things that most crews keep behind a lock."))),
        "Engineer" = list(
            "root" = list("Omni-Tool Training" = "Your omni-tool does more than the manual says it can."),
            "branches" = list(
                "Sabotage" = list(
                    "Overload" = "You burn out shields, lamps and electronics from a distance.",
                    "Sabotage" = "Weapons jam, machines stop, and nobody is quite sure why.",
                    "System Override" = "You take over what belongs to somebody else, for as long as it lasts."),
                "Machines" = list(
                    "Combat Drone" = "A small drone that follows you and keeps others busy.",
                    "Sentry Turret" = "A turret that you set up in a few seconds and carry away again.",
                    "Drone Control" = "Several machines at once, each with an order of its own."),
                "Repair" = list(
                    "Field Repairs" = "You get broken things running again with what is lying around.",
                    "Power Systems" = "You read a power grid like a map, and know where to cut it.",
                    "Master Mechanic" = "Reactors, drive cores and life support trust your hands."))),
        "Adept" = list(
            "root" = list("Biotic Training" = "You focus your amp and feel the weight of everything around you."),
            "branches" = list(
                "Force" = list(
                    "Throw" = "A short push that sends people and objects across the room.",
                    "Shockwave" = "A row of blasts that runs along the floor in front of you.",
                    "Flare" = "All your strength in one place. Better be far away from it."),
                "Gravity" = list(
                    "Pull" = "You lift someone off the ground and draw them towards you.",
                    "Stasis" = "A field that holds someone exactly where they are.",
                    "Singularity" = "A small dark point that everything loose starts to circle."),
                "Protection" = list(
                    "Barrier" = "A skin of blue light that catches what is thrown at you.",
                    "Warp Field" = "You tear at armor and barriers until they come apart.",
                    "Biotic Sphere" = "A dome that shelters everyone standing close to you."))),
        "Vanguard" = list(
            "root" = list("Close Combat" = "You feel at home at a distance where others panic."),
            "branches" = list(
                "Charge" = list(
                    "Biotic Charge" = "You cross the room in a flash and arrive with your full weight.",
                    "Momentum" = "Each charge leaves you ready for the next move.",
                    "Nova" = "You drive your fist into the ground, and everyone around you falls."),
                "Shotguns" = list(
                    "Shotguns" = "You know the spread of your weapon and how to use every step.",
                    "Point Blank" = "At arm's length, there is hardly an armor that helps.",
                    "Incendiary Ammo" = "Your shots set fire to what they hit."),
                "Resilience" = list(
                    "Barrier" = "A skin of blue light that catches what is thrown at you.",
                    "Second Wind" = "A fight that goes on for too long gives you new strength.",
                    "Annihilation Field" = "The air around you tears at anyone who comes too close."))),
        "Sentinel" = list(
            "root" = list("Combined Training" = "You use biotics and omni-tool together, without mixing them up."),
            "branches" = list(
                "Defense" = list(
                    "Tech Armor" = "Plates of hard light close around your body.",
                    "Shield Boost" = "You renew your shields, and those of the people beside you.",
                    "Detonation" = "Your armor bursts outwards when you want it to."),
                "Biotics" = list(
                    "Throw" = "A short push that sends people and objects across the room.",
                    "Warp" = "You tear at armor and barriers until they come apart.",
                    "Lift Field" = "A whole group loses the ground under its feet."),
                "Technology" = list(
                    "Overload" = "You burn out shields, lamps and electronics from a distance.",
                    "Cryo Blast" = "A burst of cold that slows people down or freezes them in place.",
                    "Field Medicine" = "Your omni-tool applies medi-gel to several people at once."))),
        "Infiltrator" = list(
            "root" = list("Stealth Training" = "You know where people look, and stand somewhere else."),
            "branches" = list(
                "Shadow" = list(
                    "Tactical Cloak" = "You bend the light around you and vanish for a short while.",
                    "Silent Steps" = "No sound from your boots, not even on metal floors.",
                    "Ghost" = "Cameras and sensors have trouble with you, even without the cloak."),
                "Marksman" = list(
                    "Sniper Rifles" = "You wait for the right moment and need only one shot.",
                    "Steady Aim" = "Your breath, your pulse and your rifle become one.",
                    "Weak Spots" = "You see at a glance where armor ends."),
                "Intrusion" = list(
                    "Decryption" = "Locks and terminals open for you, given a little time.",
                    "False Identity" = "Your papers say what they should say, and they pass a check.",
                    "Proximity Mine" = "A small surprise for whoever follows you."))))
    return trees

// What the first, second and third skill of a branch costs. The root costs 1.
/proc/SkillCosts()
    var/static/list/costs = list(1, 2, 3)
    return costs

// Returns what this number of points can really pay for, as name = 1. Everything else is
// left out: unknown names, skills without the one before them, and what is too much.
// learned: the skills that are final already. They always stay and are paid first.
/proc/CleanBuild(combat_class, list/raw, points, list/learned)
    var/list/build = list()
    var/list/trees = SkillTrees()
    var/list/tree = trees[combat_class]
    if(!tree)
        return build
    if(!istype(raw, /list))
        raw = list()
    if(!learned)
        learned = list()
    var/list/root = tree["root"]
    var/root_name = root[1]
    var/list/costs = SkillCosts()
    var/list/branches = tree["branches"]
    if(learned[root_name])
        points--
    for(var/branch in branches)
        var/step = 0
        for(var/skill in branches[branch])
            step++
            if(learned[skill])
                points -= costs[step]
    if(!learned[root_name])
        if(!raw[root_name] || points < 1)
            return build
        points--
    build[root_name] = 1
    for(var/branch in branches)
        var/step = 0
        for(var/skill in branches[branch])
            step++
            if(!learned[skill])
                if(!raw[skill] || points < costs[step])
                    break
                points -= costs[step]
            build[skill] = 1
    return build

// ---- In the game

/mob/player
    // Skills of the class being played, name = 1.
    var/list/build = list()

/mob/player/proc/HasSkill(skill)
    return !!build[skill]
