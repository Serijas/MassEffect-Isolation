// What an energy shield looks and sounds like. Included by Combat.dm.
//
// It is an electromagnetic field that clings to the body (Serijas, 27 December): heavy, industrial,
// and unstable under fire. No glass, no water rings, no frames, nothing cute. Nobody sees it until
// something disturbs it.
//   Put on       a quick power surge. Two thin rings scan the body, one up and one down, and the
//                field glows behind them, strongest when the resonance peaks. Then it is gone.
//   Recharging   when it begins, the same without a sound, and slower.
//   A hit        the blow and a burning discharge. Sparks and jagged arcs where the shot has
//                struck, and the field around that place flares up. The sound gets higher and more
//                broken, the less charge is left.
//   Critical     the same under more force: more current and bass, and half of the field shakes.
//   At 0         a brief red shimmer on the body, a few short sparks, and it is gone.
// Blue is a field that works, and red one that fails (Serijas), see ShieldColor(). Below
// SHIELD_UNSTABLE percent the whole field also flickers with every hit (Claude chose).
//
// Punchy but restrained, dramatic but efficient (Serijas): the effects run on many characters at the
// same time, so they are strong by being precise, not by size, length or the number of sparks.
//
// None of this changes how a shield works, that is in Gear.dm. The pictures are made by
// Tools\draw_shield.py, the sounds by Tools\make_sounds.py. All effects hang on the character,
// so they move along, and are gone with it.

// Dream Maker can put this file before the others in ME5.dme, so it asks for what it needs.
#include "Vision.dm"
#include "Combat.dm"

// How many sounds there are for a hit, shield_hit1 for a full shield up to the highest one, and
// as many for a critical one, shield_crit1 and so on.
#define SHIELD_SOUNDS 6
// Percent of the charge. The field turns red between these two.
#define SHIELD_BLUE_FROM 80
#define SHIELD_RED_FROM 10
#define SHIELD_UNSTABLE 35
// The most damage of a shot for a small and for a medium discharge. Everything above is large.
#define DISCHARGE_SMALL 10
#define DISCHARGE_MEDIUM 20
#define DISCHARGE_CRITICAL 4
#define SHIELD_FRAMES 7
// Tenths of a second for one frame.
#define DISCHARGE_FRAME 0.6
#define DISCHARGE_FRAME_CRITICAL 0.8
#define RUPTURE_FRAME 0.5
// For the rings from one end of the body to the other. The first is the length of the surge in
// the sound shield_on.
#define FIELD_SURGES_ON 3.4
#define FIELD_RECHARGES 12
// How long the field shimmers before it breaks. The knock in the sound shield_down comes then.
#define FIELD_SHIMMERS 1.2
// Pixels from the middle of the body to where the rings begin and end.
#define RING_WAY 66

/obj/effect/shield
    name = "energy shield"
    mouse_opacity = 0
    plane = BODY_EFFECTS_PLANE
    layer = 91

// Stands upright, also on someone who lies on the floor.
/obj/effect/shield/discharge
    icon = 'ShieldSparks.dmi'
    layer = 92
    appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM

// These lie down and lean together with the body. The picture is 128 x 192, with the body in
// the middle.
/obj/effect/shield/around
    icon = 'ShieldField.dmi'
    layer = 93
    pixel_x = -32
    pixel_y = -32

// The body itself as light, whatever it looks like.
/obj/effect/shield/field
    vis_flags = VIS_INHERIT_ICON | VIS_INHERIT_ICON_STATE | VIS_INHERIT_DIR

/mob/player
    // The rings and the glow while the field builds up. A hit ends them.
    var/tmp/list/shield_buildup

/mob/player/proc/ShowsShield()
    return !is_ghosting && isturf(loc)

/mob/player/proc/AddShieldEffect(obj/effect/shield/effect, time)
    vis_contents += effect
    ShowsOnBody(effect, time)
    spawn(time)
        vis_contents -= effect

// How red the field is, from 0 for blue to 1, by the percent that are left.
/proc/ShieldRedness(integrity)
    return max(0, min((SHIELD_BLUE_FROM - integrity) / (SHIELD_BLUE_FROM - SHIELD_RED_FROM), 1))

// Turns the blue of the pictures red: red and blue change places, and there is less green.
/proc/ShieldColor(redness)
    var/rest = 1 - redness
    return list(rest,0,redness * 0.5, 0,1 - redness * 0.3,redness * 0.3, redness,0,rest)

// The same for the light on the body. A little of its shading stays.
/proc/FieldColor(redness)
    var/rest = 1 - redness
    var/red = 0.05 * rest + 0.2 * redness
    var/green = 0.1 * rest + 0.03 * redness
    var/blue = 0.2 * rest + 0.03 * redness
    return list(red,green,blue,0, red,green,blue,0, red,green,blue,0, 0,0,0,1, 0.06 * rest + 0.8 * redness,0.42 * rest,0.9 * rest + 0.04 * redness,0)

// The mask says which parts of the field glow, see ShieldField.dmi. It can lie beside the middle
// of the body, in pixels.
/mob/player/proc/ShieldField(mask, redness, time, mask_x = 0, mask_y = 0)
    var/obj/effect/shield/field/field = new
    field.color = FieldColor(redness)
    field.filters += filter(type = "outline", size = 1, color = redness > 0.5 ? "#ff8a6ac0" : "#7fc8ffc0", name = "edge")
    field.filters += filter(type = "alpha", icon = icon('ShieldField.dmi', mask), x = mask_x, y = mask_y, name = "mask")
    AddShieldEffect(field, time)
    return field

// One frame after another. They are states of their own, so every effect begins at the first one.
/proc/PlayFrames(obj/effect/shield/effect, state, frame_time, wait = 0)
    effect.icon_state = wait ? "" : "[state]_1"
    if(wait)
        animate(effect, icon_state = "", time = wait)
        animate(icon_state = "[state]_1", time = frame_time)
    else
        animate(effect, icon_state = "[state]_1", time = frame_time)
    for(var/frame in 2 to SHIELD_FRAMES)
        animate(icon_state = "[state]_[frame]", time = frame_time)

// ---- The field builds up

// Called by Wear() in Inventory.dm.
/mob/player/proc/ShieldPutOn()
    if(!ShowsShield())
        return
    CombatSound(src, "shield_on", 80)
    BuildField(FIELD_SURGES_ON, 4)

// Called by the shield in Gear.dm when it begins to recharge.
/mob/player/proc/ShieldCharges()
    if(ShowsShield())
        BuildField(FIELD_RECHARGES, 6)

// The rings need `time` for the whole body, and then the glow needs `fades` to disappear.
/mob/player/proc/BuildField(time, fades)
    EndBuildup()
    var/list/parts = list()
    for(var/way in list(1, -1))
        var/obj/effect/shield/around/ring = new
        ring.icon_state = way > 0 ? "ring_1" : "ring_2"
        ring.transform = matrix(1, 0, 0, 0, 1, -way * RING_WAY)
        animate(ring, transform = matrix(1, 0, 0, 0, 1, way * RING_WAY), time = time)
        animate(alpha = 0, time = 1)
        AddShieldEffect(ring, time + 1)
        parts += ring
        // Glows where the ring has been, and brighter the longer it takes.
        var/obj/effect/shield/field/field = ShieldField(way > 0 ? "trail_up" : "trail_down", 0, time + fades, 0, -way * RING_WAY)
        field.alpha = 110
        animate(field, alpha = 235, time = time, easing = QUAD_EASING | EASE_IN)
        animate(alpha = 120, time = fades * 0.25)
        animate(alpha = 150, time = fades * 0.15)
        animate(alpha = 0, time = fades * 0.6)
        // Without this flag it would end the animation above.
        animate(field.filters["mask"], y = way * RING_WAY, time = time, flags = ANIMATION_PARALLEL)
        parts += field
    shield_buildup = parts

/mob/player/proc/EndBuildup()
    if(shield_buildup)
        vis_contents -= shield_buildup
        shield_buildup = null

// ---- The field is hit. Called by the shield in Gear.dm.

// The integrity is what is left after the hit, in percent. The spots are where the shots of
// this hit have struck, see ShieldSpot(). Without any it was damage from everywhere.
/mob/player/proc/ShieldStruck(damage, integrity, list/spots, is_critical)
    if(!ShowsShield())
        return
    EndBuildup()
    if(!length(spots))
        spots = list(ShieldSpot(HitSpot(GUN_HEIGHT, "torso")))
    var/redness = ShieldRedness(integrity)
    for(var/i in 1 to spots.len)
        // Of a critical blast, the pellet in the middle makes the strongest one.
        ShieldDischarge(spots[i], DischargeSize(damage / spots.len, is_critical && i == 1), redness)
    if(integrity <= 0)
        FieldRuptures()
        CombatSound(src, "shield_down", 85)
        return
    // Harder hits are louder. A little different every time, but far less than from one step to
    // the next.
    CombatSound(src, "shield_[is_critical ? "crit" : "hit"][ShieldSound(integrity)]", min(90, 60 + round(damage / 2, 1)), rand(985, 1015) / 1000)
    if(is_critical || integrity <= SHIELD_UNSTABLE)
        FieldFlickers(integrity, redness)

/proc/ShieldSound(integrity)
    return 1 + round((100 - integrity) * (SHIELD_SOUNDS - 1) / 100, 1)

/proc/DischargeSize(damage, is_critical)
    if(is_critical)
        return DISCHARGE_CRITICAL
    return damage <= DISCHARGE_SMALL ? 1 : damage <= DISCHARGE_MEDIUM ? 2 : 3

// From a place beside BodyPlace(), like that of HitSpot(), to pixels from the middle of the tile.
/mob/player/proc/ShieldSpot(list/spot)
    var/size = world.icon_size
    var/list/body = BodyPlace()
    return list(body[1] - (x - 0.5) * size + spot[1], body[2] - (y - 0.5) * size + spot[2])

// The same place on the picture of the body before it was moved or laid down, in pixels from the
// middle of the picture.
/mob/player/proc/SpotOnPicture(list/spot)
    var/matrix/back = transform
    back = ~back
    var/up = spot[2] + world.icon_size / 2 - BODY_HEIGHT / 2 - HigherMiddle()
    return list(round(back.a * spot[1] + back.b * up + back.c, 1), round(back.d * spot[1] + back.e * up + back.f, 1))

// Every one is on its own, so any number of them can run at the same time.
/mob/player/proc/ShieldDischarge(list/spot, size, redness)
    var/frame_time = size == DISCHARGE_CRITICAL ? DISCHARGE_FRAME_CRITICAL : DISCHARGE_FRAME
    var/time = frame_time * SHIELD_FRAMES
    var/obj/effect/shield/discharge/sparks = new
    // The picture is 128 x 128.
    sparks.pixel_x = round(spot[1], 1) - 32
    sparks.pixel_y = round(spot[2], 1) - 32
    sparks.color = ShieldColor(redness)
    sparks.transform = matrix(pick(-1, 1), 0, 0, 0, pick(-1, 1), 0)
    PlayFrames(sparks, "[size]_[rand(1, 2)]", frame_time)
    AddShieldEffect(sparks, time)
    // The surface around it flares up twice.
    var/list/place = SpotOnPicture(spot)
    var/obj/effect/shield/field/field = ShieldField("patch_[size]", redness, time, place[1], place[2])
    animate(field, alpha = 130, time = time * 0.25)
    animate(alpha = 230, time = time * 0.15)
    animate(alpha = 0, time = time * 0.6)

// The whole field can hardly hold: the less is left, the brighter.
/mob/player/proc/FieldFlickers(integrity, redness)
    var/strength = max(80, 150 - integrity)
    var/first = rand(1, 4)
    for(var/i in 0 to 1)
        var/obj/effect/shield/field/field = ShieldField("storm_[(first + i) % 4 + 1]", redness, 4)
        // First the one, then the other.
        field.alpha = i ? 0 : strength
        animate(field, alpha = i ? 0 : round(strength * 0.6, 1), time = 1)
        animate(alpha = i ? round(strength * 0.8, 1) : 0, time = 0.4)
        animate(alpha = 0, time = 2.4)

// The shield fails. That says that someone is vulnerable now, so it stays on their body and is
// gone at once: a faint red shimmer, then a few short sparks (Serijas).
/mob/player/proc/FieldRuptures()
    var/obj/effect/shield/field/field = ShieldField("storm_[rand(1, 4)]", 1, FIELD_SHIMMERS + 1.2)
    // Paler than the red of a hit, with more of the body in it.
    field.color = list(0.3,0.12,0.12,0, 0.3,0.12,0.12,0, 0.2,0.08,0.1,0, 0,0,0,1, 0.4,0.03,0.05,0)
    field.alpha = 70
    animate(field, alpha = 125, time = FIELD_SHIMMERS * 0.4)
    animate(alpha = 80, time = FIELD_SHIMMERS * 0.25)
    animate(alpha = 140, time = FIELD_SHIMMERS * 0.35)
    animate(alpha = 0, time = 1.2)
    var/obj/effect/shield/around/sparks = new
    sparks.color = ShieldColor(1)
    sparks.transform = matrix(pick(-1, 1), 0, 0, 0, 1, 0)
    PlayFrames(sparks, "rupture", RUPTURE_FRAME, FIELD_SHIMMERS)
    AddShieldEffect(sparks, FIELD_SHIMMERS + RUPTURE_FRAME * SHIELD_FRAMES)
