# Mass Effect Isolation

A game for [BYOND](https://www.byond.com/), set in the Mass Effect universe. This is a fan project and has no connection to BioWare or EA.

## Before you compile

Add `metheme.ogg` and `meuniverse.ogg` to the game folder, next to `ME5.dme`. The game doesn't compile without them. They are commercial music, so they are not in this repository. Then open `ME5.dme` in Dream Maker and compile it.

## Contributing

Pull requests are welcome. Fork the repository, make your changes on a branch and open a pull request against `main`.

## Changes

### 0.06a (30 December 2026)

- Lights on ship walls and their glow stay behind all pillars and wallcaps
- The front pillar is slimmer, in walls, standing alone and as a wallcap

### 0.06 (30 December 2026)

- Radial menu on Shift: a ring with places for weapons and sidearms, and room for abilities later. Holding or pressing Shift can be chosen in the settings
- The ring replaces holding Alt: while it is open, the aim stays in place and the mouse is free for menus and items
- After closing the ring, the aim goes on where it was instead of jumping to the mouse
- Running is now on Space instead of Shift
- Hairstyles for humans and quarians, in any color
- Eyes for every race, in any color
- New section Special in the character creator: tattoos for humans, crest, face and body markings for asari, face markings for turians, morphs for salarians, plates for krogans, eye glow for quarians
- Quarians can choose between Migrant Fleet and Sol-born (no effect in the game yet)
- Bodies and some clothes are redrawn
- Shots, muzzle flashes and hits are blue for every gun
- The Mantis has a new, much louder shot that is heard farther away, and a heavy hit sound of its own
- Cooling a gun can be seen and heard: the heat bar turns blue and sinks, the gun hisses, and two notes tell that a locked gun can fire again
- The intro has a new song and new texts, and its steps follow the music
- New lines at the bottom of the title screen
- For map makers: a large ship set with floors, walls, windows, pillars, wallcaps, seats, holo monitors, furniture and lights. Most walls, pillars and sofas join by themselves
- For map makers: sorted palettes for the map editor
- For map makers: Map Preview, a window that shows the map as it looks in the game. Its source code is in Tools/MapPreview, and build.ps1 builds it
- For modders: hairstyles, eyes, special features, outfits and armor are simple lists that can be changed without other code

### 0.05a (28 December 2026)

- Quarians can be played, and the bodies of all races are redrawn
- Clothes, armor and headgear are visible on the body
- Character creator: new tabs Outfitter and Loadout to choose clothes, and to buy weapons, armor, helmets, barriers and utilities for the next round
- Every race has five backgrounds of its own, each with its own outfit
- Every race has a bonus on two attributes (attributes have no effect in the game yet)
- Characters can have an About text that others read in the right-click menu
- Helmets protect the head
- Two sniper rifles: the Mantis with single heavy shots and the Incisor with bursts of three
- Drawn guns are visible in the hands and follow the aim, and shots leave the muzzle
- The view slides towards the mouse while aiming, much farther with sniper rifles
- Hold Alt to keep the aim in place and use the mouse for menus and items
- Blood on floors and walls, with trails, puddles and footprints, in a different color for most races
- New effects and sounds for energy shields
- Shields wait 5 seconds longer before they recharge
- Shotguns have a much stronger recoil
- Doors can be opened from cover, and nobody can lean out past a closed door
- Dead bodies can still be damaged
- Shots at arms and legs land where they are drawn, also from the side
- The darkness behind the character begins farther away
- Players always see the effects on their own character
- Smaller fixes to the intro and other windows

### 0.04b (27 December 2026)

Character creator:
- Body height in 7 steps and body width in 3 steps, only for looks
- Skin colors are limited, so humans don't get too bright and Asari don't turn grey
- The hologram builds up from the feet to the head and flickers now and then
- A clear hint when a character has no name yet

Combat:
- Guns stay holstered until you draw them, and can't fire before they are ready
- The reticle settles while a gun is drawn, and the weapon card lights up and says "In hand"
- New sounds and chat lines for drawing and holstering
- Better Precision against targets up to 3 tiles away
- Shots and pellets fly in straight lines
- Shotguns throw people back from 1 to 2 tiles away, and critical hits also knock them down

Stress:
- Every hit that gets past the shield adds Stress, and so does every shotgun pellet
- Stress goes away more slowly
- Getting into cover calms you quickly for a moment, once a minute
- Bleeding has to be treated before Stress goes away. In cover, that only counts for the head, chest and stomach

Items:
- Drag things out of the inventory to drop them nearby or throw them up to 5 tiles
- Things stay visible at the mouse while you drag them
- Left click a thing next to you to pick it up
- "Search" in the right-click menu lists what lies on a tile

### 0.04a (first upload)

Refinement on Combat:
- Heating / Reload System (Solid so far)
- Adding Recoil to shots (May need to be adjusted for each gun in the future)
- Allow to target tiles simply by shooting at them
- Bleeding & Consequence of Bleeding (Experimental)
- Stress System (Experimental)
- Standing, Crouching, Lying Prone
- Directional lay down/Prone portrayed by darkening the sprite
- Prone reduces movement speed
- Various consequences added to Body Parts receiving "Maimed" status

Also new:
- Pistols, assault rifles and shotguns, with sounds and burn marks where shots land
- Shields, armor, medi-gel and repair kits
- Inventory with slots and bags, and a figure to choose which body part to aim at
- Cover, peeking, blind fire and suppression
- Five character slots, shown as data chips on the title screen
- Skill trees, Competency, and Paragon and Renegade levels (skills and attributes have no effect in the game yet)
