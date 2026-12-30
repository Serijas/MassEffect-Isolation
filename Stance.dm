// The stance icon at the bottom left of the game window. Included by Combat.dm.
//
// TEMPORARY: it goes away when the bodies have poses of their own (Serijas). To remove
// it, search for "stance" in Combat.dm, CombatHud.dm and InterfaceSettings.dm and delete
// what belongs to the icon. The first block here, with the keys X and V, can stay.
//
// Crouching is only shown so far. Prone lies down and crawls, 75% slower: IsProne() and
// LegFactor() in Health.dm. Whoever has lost a leg can only crawl.

// The values are the names of the pictures in Stance.dmi.
#define STANCE_STANDING "standing"
#define STANCE_CROUCHED "crouched"
#define STANCE_PRONE "prone"

/mob/player
    var/tmp/stance = STANCE_STANDING

/mob/player/verb/Crouch()
    set name = "Crouch"
    set category = "Combat"
    SwitchStance(STANCE_CROUCHED)

/mob/player/verb/Prone()
    set name = "Prone"
    set category = "Combat"
    SwitchStance(STANCE_PRONE)

// The same key again stands up.
/mob/player/proc/SwitchStance(new_stance)
    if(!CanAct())
        return
    if(IsLost("left_leg") || IsLost("right_leg"))
        ChatLine("You can only crawl.")
        return
    var/was_prone = IsProne()
    stance = stance == new_stance ? STANCE_STANDING : new_stance
    if(IsProne() && !was_prone)
        LieDown()
    else if(was_prone && !IsProne())
        ShowOffset(3)
    if(client)
        client.UpdateStance()

// ---- The icon. Tools\draw_stance.py draws Stance.dmi.

/obj/effect/hud/stance
    icon = 'Stance.dmi'
    icon_state = STANCE_STANDING
    // The left bottom corner of the map, 10 pixels inwards.
    screen_loc = "WEST:10,SOUTH:10"

// Red in the picture becomes the accent color, green a lighter and blue a darker one.
/client/proc/ColorStance()
    if(!combat_hud)
        return
    var/obj/effect/hud/figure = combat_hud["stance"]
    var/accent = style["accent"]
    figure.color = list(accent, MixColors(accent, "#FFFFFF", 0.6), MixColors(accent, "#000000", 0.4))

// Whoever is on the floor for another reason is shown lying, too.
/client/proc/UpdateStance()
    var/mob/player/player = mob
    if(!combat_hud || !istype(player))
        return
    var/obj/effect/hud/figure = combat_hud["stance"]
    var/shown = player.IsFlat() ? STANCE_PRONE : player.stance
    if(figure.icon_state == shown)
        return
    figure.icon_state = shown
    figure.alpha = 90
    animate(figure, alpha = 255, time = 3)
