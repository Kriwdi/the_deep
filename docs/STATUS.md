# Build status

What exists in the game today, mapped to the GDD. Update this file with every feature.

## v0.31 – throwing, a proper shark, no more flicker

- **Throwing** (`Diver._begin_throw` / `_release_throw`): a tap on the drop key (G, pad: d-pad down) still lets the item go just ahead with a flick of the wrist; holding it winds up a throw (the right hand draws back with the item, the left reaches out to aim, trembling at full power after about 1.2 s) and letting go throws it along the aim, 4–15 m/s. Water drag slows it and it sinks a little (in air it falls), it stops against rock and props (`Diver._throw_path`). Every peer plays the same flight (`Dive.request_throw` → `Pickup.fly_along`: the item tumbles along the path with a trail of bubbles) and it can only be taken once it has landed; teammates see the thrower's arm cock back and whip forward (`DiverRig.throw_t`). The "Dropped" feed line is gone.
- **Reef shark** remodelled: a pointed snout, a deep chest and a long taper into a slim tail stock; crisp countershading (dark back, a line along the flank, pale belly), five gill slits, the mouth, eyes; fins with thickness and dark edges: a tall curved dorsal, a second dorsal, long swept-back pectorals, pelvic and anal fins and a notched tail with a long upper lobe. Darker overall, so the bright shallows no longer wash it out white.
- **Flicker fixed**: things no longer blink at the edge of their draw distance (they fade out over the last quarter of their range on Medium and up); the camera's far plane follows the clear water only (a silt cloud or the murk no longer pulls it in and out, which made distant things blink) and closes in slowly; the sun's shadows switch with a gap, so they cannot flick on and off at dusk or depth; old lamps waver softly instead of strobing; the air stations' marker light pulses softly (the lamp itself still blinks bright).

## v0.30 – a new deep world: the Lantern Gardens

- **Lantern Gardens** (`LanternGardens`, biome `lumen`): a third world for stage 3, beside the mine and the Frozen Trench, so stage 3 now rolls one of three (`Biome.STAGES`). A canyon 114–174 m deep under a rock overhang where nothing comes from above but everything glows: lantern coral (dark stalks, glowing bulbs; `shaders/lantern.gdshader`) lights the floor in slow waves of light that roll through whole groves in world space, tall lantern towers stand out far off in the dark, soft fans and sponges between them. Cold but not icy (5.5 → 4 °C), sea-green jellyfish, a shimmering major-seventh theme (`music_lumen`) and its own ambient sounds.
- **Layout**: the kelp plan mirrored and sunk 50 m (`ZoneLayout._define_lumen`), open water under a rock roof at 92 m (tall walls into the dark). Route 1, the **Flash Channel**, is narrow and lined with flash anemones; route 2, the **Garden Steps**, is wide and terraced, with the air pocket and glowfalls drifting over it.
- **Set pieces**: the team lands inside a ring of lanterns; a **whale fall** lies in the central basin (spine, arching ribs, the skull and splayed jaws, red bone worms and pale bacterial mats, round colliders only) with a case, a strong box and a power cell; the **Lantern Grove** is a ring of seven tall towers in the far basin with a crate and a cell at its foot. Route scenes: lantern rings round old bones, toppled survey lights, cairns grown over with coral.
- **New hazards**: *flash anemones* (`FlashAnemone`) brighten for about a second and a half when a diver comes within 4.6 m (a fair warning: back off and nothing happens), then fire a blinding sting at everyone within 3.4 m (damage, −25 stamina) and need 6 s to recharge; *glowfalls* (`Glowfall`) are hanging curtains of stinging light threads that drift slowly round their spot on the shared clock (every peer sees them in the same place): swimming through one stings and numbs.
- **Checked**: hole test, stuck test, air budget (longest stretch 49 % of a tank on Normal, 3 pockets, 1 air station, 26 spare oxygen, 34 crates), smoke and net tests. Logbook entries: flash anemone, glowfall, Lantern Grove (the whale fall shares the Lake of the Dead's entry).

## v0.29 – faster, and a quieter screen

- **Rendering budget** (`ZoneCulling`, run at the end of every zone build): small things get a visibility range by their size (a pebble is not drawn 60 m away, a boulder still is), tiny meshes cast no shadow, point and spot lights fade out with distance. The camera's far plane now follows the fog (`Atmosphere.far_for`): what the water hides is not drawn at all. The sun casts no shadows once it is too dim to see (deep water).
- **Measured** with the new `tests/render_test.tscn` across all 11 worlds: draw calls per frame 1500 → 323 (−78 %), objects in view 1654 → 360, primitives 2.3 M → 1.1 M (−52 %); frame time on the software renderer −27 %. `tests/perf_test.tscn` measures the CPU side (1.6–2.9 ms a frame of scripts and physics, no leak between zones; meshes drawn at any distance per zone 1600–2200 → about 500).
- **Graphics options**: presets Low / Medium / High / Ultra (shadow splits and atlas size, soft shadows, SSAO / SSIL quality and half resolution, glow, volumetric fog, MSAA or FXAA, marine snow, how far small things are drawn, the torch's shadow), render resolution 100 / 85 / 75 / 60 % with FSR upscaling, a frame limit (none, 30–144) and an FPS counter. The options menu has two columns.
- **Dive computer** (bottom left), redrawn without words: three rings (oxygen with the % in the middle, health and stamina inside it), the depth as one big number with a rate arrow; small icon gauges for cold, pressure strain and torch battery appear only while they matter.
- **Less text on screen**: the top-left box is an icon strip (cell pips, coins, clock) with one compact row per teammate (colour, air and health bars, depth, a pulsing mark when they need help); teammate arrows at the screen edge show only the distance and never stack; the message feed keeps 3 short lines; logbook finds come as one line; the zone goal, the start-pack and beacon hints and the controls card show only the first time (H brings the card back); "mask on / off", "picked up" and "used" lines are gone (sound, animation and the hotbar say it).

## v0.28 – new kit, a fairer air budget, a proper way into the dive

- **Loading screen**: launching from the Dive Planner (and restarts, and joining a dive under way) no longer freezes and drops you into the level. A `LoadingScreen` fades in over deep water (swaying light shafts, caustics, rising bubbles), shows the zone's name, depths and the chosen difficulty, and follows the zone being built a step per frame (`Zone.staged`, `build_progress`, `build_stage`: "Shaping the seafloor", "Sinking wrecks and ruins", "Releasing the fish"…) with a glowing progress line and a tip, then fades out once the team can play.
- **Dive Planner**: only the difficulty is picked there now: four cards (Easy, Normal, Hard, Extreme) with what each changes (air use, cold, damage, air-station rate, supplies) and a launch button. Every dive from the lobby starts at the top on the route the seed rolls. The console itself is a new chart table: a rounded pedestal, a slanted glass with a live sonar chart (contours, grid, sweep, the blinking dive site), a brass rim, keys pulsing along the lip, a red launch lever and a gooseneck lamp.
- **Team lost**: a wiped team can only start a new lobby (or leave); no retry or new dive from the wipe screen or the pause menu.
- **Controls card**: the help panel is a small two-column card (key, action) in 12 px type, gone after 14 s; H brings it back.
- **New kit** (with models, icons, first-person use animations, loot in crates):
  - *Light stick*: bend, shake, drop: it sinks to the floor and glows in your colour for the rest of the zone (shared with the team). One in the start pack from Zone 3 down.
  - *Stim shot*: an auto-injector into the thigh: full stamina, no exhaustion, −40 strain, +10 health, and 20 s of sprinting without stamina cost.
  - *Hand sonar*: a ping that marks unopened crates, power cells, treasure, spare oxygen and air stations within 80 m for 25 s, and gives mimics away (red).
- **Air budget** (`AirBudget`, `tests/balance_test.tscn`): the route is measured for the longest stretch between two breaths (air pockets, open sky with the climb, air stations, with detours of up to 30 m). The newer worlds needed 80–94 % of a tank on Normal for their longest stretch. **Air stations** (`AirStation`: three cylinders on a skid, a regulator on a hose, a green double-blink strobe) now stand beside the route in the middle of every stretch over 300 m; staying beside one refills the tank. Every world's longest stretch is now 32–49 % of a tank on Normal, so even Extreme fits in one (a tunnel bored through rock does not count as open sky).
- **Difficulty** now also sets the air-station refill rate (9 / 6 / 4 / 3 % per second), the start pack (Easy: +2 oxygen and a medkit; Extreme: one oxygen fewer) and the chance of an extra item per crate (40 / 20 / 12 / 6 %); Extreme's air use is ×1.4 (was ×1.45).
- **Icon**: DEEP has its own icon (a brass porthole with a diver going down into the deep), drawn by `tools/gen_icon.py`: the game window, the exe, the desktop and Start menu shortcuts, the installer and the uninstall entry use it.

## v0.27 – teammates who can help each other

- **Handing over and treating**: E on a teammate with an item in hand. A supply they need (oxygen tank below 90 % air, medkit below 90 health, heat pack when cold) is used straight on them; any other item (cells, flares, treasure, the scooter) is handed over and lands in their bag (or at their feet when it is full). Empty-handed, E still shares air from your own tank. Warmth is now synced, so every peer knows who is freezing.
- **Callouts**: hold V (gamepad: R3), point with the mouse or right stick at a slice of the wheel and let go: Follow me, Over here, Wait, Go ahead, Help!, Low on air!, Danger!, Thanks. Everyone sees "Name: …" in the feed and hears a radio chirp where the speaker is; the speaker raises an arm and waves. "Over here" and "Danger!" (red) also mark the aimed spot; "Help!" and "Low on air!" flag the speaker as in trouble for 20 s.
- **Where the team is** (`TeamLayer`): teammates off screen get an arrow at the screen edge with name and distance, distant ones their distance under the name tag. A teammate in trouble (low air, badly hurt, freezing, calling for help) gets a pulsing red ring and the reason, the team panel marks them, and the first time the HUD says so with a soft beep. Fallen teammates' remains show a small cross when near.
- **Buddy system**: with a living teammate within 8 m your breathing is calmer (8 % less air used, pressure strain eases); the team panel shows it.
- New one-time tips for callouts and for treating a teammate; the help text, the controls list (rebindable "Callouts") and the gamepad line include them.

## v0.26 – ships you cannot get stuck on, animals that react, sound that answers

- **Fixed getting stuck at the dive boat**: its collider was the whole visual mesh, rails, ladder, tank rack and mast included, and a diver pushed against the boat was wedged in 38 of 48 approaches. It now collides as three smooth convex pieces (the hull, flat at deck height, the wheelhouse and the dive platform). New `tests/ship_test.tscn` swims a bot at the boat and the harbour wreck from every side and at several heights (`z2`: the freighter halves and the ferry) and fails on any rescue.
- **The Twilight Wrecks' hulls**: a heeled freighter half met the floor at a sharp angle a diver could be pressed into, and the ferry lay across a slope so the ground poked into its hold. Hulls on the floor now get a convex skirt from their lower half down into the ground (`Wrecks.ground_skirt`); the ferry, whose open hull lying on its side kept leaving new slots against the ground, now collides as one smooth convex lump lifted clear of the slope and skirted under the side it lies on, and the lamp, crate, relic and buoy that sat in its hold now lie on its upturned side.
- **Animals react to the world**: a crate bursting open, the arrival buoy's sonar sweep or a lit flare startles everything near it (`SeaLife.disturb`): schools dart away, turtles and big fish flee, crabs bolt, octopuses ink, vampire squid flare.
- **Predators part the schools**: fish schools give reef sharks a wide berth and scatter when the leviathan passes (group `predators`).
- **Fish come to the torch**: in the dark zones (mine, abyss, city, lake, temple, ice) a small swarm of pale fish gathers a few metres ahead of your mask while the torch is on, trails behind when you turn, and fades back into the dark when you switch it off (`TorchSwarm`, local to each player).
- **Turtles breathe**: under open sky a turtle climbs to the surface every couple of minutes for a breath and glides back down.
- **Octopus camouflage**: a resting octopus slowly fades into the rock and silt colours round it, with waves of shade over its skin; it shows its own colour when it moves and flushes red when alarmed.
- **Tension music**: a low pulse and a dissonant swell fade in under the music when danger is near (getting hurt, low air, a moray striking close, the leviathan's wake, a shark circling you) and the music dips under it (`Sfx.alert`).
- **Rooms sound like rooms**: caves, closed caverns and low overhangs ring with reverb, air pockets and the station hall a little, open water barely.
- **New sounds**: a shark's pressure swish as it passes close, the octopus's squirt of ink, the vampire squid's glassy shimmer, a school's flutter when it scatters, a discovery chime for new logbook entries.
- **Safe room theme**: a warm, slow piece with a music-box line plays in every safe room.

## v0.25 – new creatures, livelier original zones

- **Reef octopus** (Zone 1 reef, Kelp Forest, Twilight Wrecks): rests in the open with its arms curling, now and then crawls to a new spot on its arms. A diver coming close makes it flush red, squirt a drifting cloud of ink and jet away mantle first, arms trailing; it settles and fades back to its colour (`Octopus`, logbook entry).
- **Grey reef shark** (reef, kelp, wrecks): patrols a long loop on the shared clock, banking into its turns. It gets curious about the nearest diver, circles them at a few metres for a while, then loses interest and swims on. Harmless, but unnerving (`ReefShark`).
- **Vampire squid** (abyss, Lake of the Dead, Lost City, Frozen Trench, Ember Rift): hovers rowing its ear fins with its webbed cloak breathing. Come close or shine a torch on it and it turns its cloak inside out over itself, flashes its arm tips and leaves a cloud of glowing blue sparks as a decoy, drifting off (`VampireSquid`).
- **Siphonophores** (Midnight Abyss): strings of glowing zooids many metres long hang in the black water and sway; waves of light run down them (`Siphonophore`).
- **Twilight Wrecks dressed**: anemone colonies grow on the container roofs, sponges at their feet, oil drums spilled round them, and gardens of sea fans, barrel sponges, anemones and brittle stars on the open floor. The cold seep's bacterial mats are soft-edged patches draped over the floor instead of flat glowing discs floating on the slope.
- **The mine dressed**: ore carts tipped over with spilled ore, rubble heaps, glowing crystal veins in the walls with a faint light of their own, chains hanging from the roof.
- **Midnight Abyss dressed**: meadows of glowing sea pens and pale glass sponges with brittle stars between them.
- All of it comes from its own seeded RNG after everything else (`Zone._add_wildlife`, `DeepDressing`), so layout and loot are unchanged; nothing of it collides.

## v0.24 – living creatures, renovated worlds

- **Creatures move like animals**: fish, turtles, rays and the lure fish bank into their turns and their bodies curve with them (creature shader `bend`, script-driven `clock` so the tail can speed up smoothly). A diver coming close startles them: a dart away with a burst of fast beats, then they settle back onto their course. Schools circle banked towards their centre, each fish beating its tail at its own rate, and scatter individually when startled before closing up again.
- **Sea turtles** swim with real strokes: both front flippers sweep down and back together, recover slowly, and after a few strokes it glides with flippers held back; the rear flippers steer and the head turns towards a nearby diver.
- **Crabs** walk sideways along their motion with a scuttling gait, and rear up with claws raised in a short stand-off before bolting. **Jellyfish** jet upwards with each squeeze of the bell and sink between, the bell swaying. **The leviathan** banks into its endless circle, deeper on its low passes.
- **Kelp Forest**: real giant kelp, golden-brown, long rippled blades lifting and drooping from gas floats all along the stipe, a streaming canopy at the top. The research habitat has hull frames, pipe runs, a bow viewing dome, barnacle fouling and kelp growing off its back.
- **Frozen Trench**: brine pools and the warm seep's bacterial mats are irregular, soft-edged patches (`MeshLib.puddle_into`) instead of hexagons; icicles are fluted clusters with drip rings and a frosted cap, less glowing.
- **Ember Rift / Caldera Heart**: ash-brown water instead of pure red, a little more light; lava seams glow molten orange in the middle and dull red at the lips instead of white. The lost lander is a proper deep lander: pressure sphere in a tubular cage on a skid ring, thruster pods, hatch ring and viewport, floodlight bar, folded sample arm and basket, one leg buckled.
- **Lake of the Dead**: gnarled dead trees (wandering, knotted trunks flaring into the roots, splintered tops, weathered texture); grave lights are soft glows instead of hard-edged discs; the brine lake is a dark mirror with slow, long ripples and a pale sheen.
- **Drowned Temple**: darker, weathered stone (columns, altar, rubble, traps); the dart walls have rounded pillars with a plinth, a carved lipped ring round each dart mouth and worn grooves between the rows.

## v0.23 – weathered worlds, serious animations, the way down

- **The way down**: going through the hatch no longer cuts straight to the next zone. The view sinks into deep blue-black, the next zone is built behind it, and the team drops through the water column: bubbles stream up past the mask, marine snow rises, the light shafts from above die out, a depth gauge rolls down to the new depth under the next zone's name, then the new zone fades in (`DescentTransition`, on every peer).
- **Arrival silt and the arrival buoy**: every deeper zone starts hidden in thick silt stirred up by the arrival. A sonar buoy stands on the drop cage beside the supply case, blinking red. Any diver can switch it on (host RPC, kept in the dive data for late joiners): its float rises on its line with a cyan lamp, a sonar sweep rolls out over the floor and the silt settles over a few seconds for the whole team; afterwards it pings softly now and then (`ArrivalBeacon`, logbook entry).
- **No raw cubes anywhere**: every procedural block (`MeshLib.box_into`) now has chamfered edges and corners, with a flat inner panel on each face so smooth shading only softens the edges. This reaches every zone and world at once: crates, wreck parts, rubble, house fronts, mine timber, temple traps.
- **The Lost City renovated**: the stone is a darker, warmer, weathered sandstone instead of glaring white; gate pillars, aqueduct piers and spans, altars and the stepped pyramid are rounded blocks with varied shades, worn cornices, deep-water sponges, fans and cup corals growing on their tops and ledges, and chips of stone fallen round their feet (decoration from its own seeded stream, so layout and loot stay the same). The obelisk steps, the shifting pillars, the crusher and the sentinel plinths are rounded too.
- **Drowned Temple columns** are turned: a moulded round base, a fluted tapering shaft and a flared capital under a soft abacus. **The Lake's stone circle** is nine weathered menhirs (scanned boulders stood on end, round colliders) instead of slabs.
- **The exit hatch** is a proper pressure door: a heavy rim round a lit airlock throat, a hinged door with a brass locking wheel, and three cell sockets with lamps. Each installed cell slides into its socket with a flash; the last one spins the wheel and cracks the door open on the airlock light; finishing the zone swings it wide (on every peer).
- **Climbing out**: hauling yourself out of the water onto a ledge plants both palms on the edge and presses you up (first person).
- **Death**: the fallen diver's remains slump over and sink to the floor with a last breath of bubbles, settling in a puff of silt, instead of appearing there.
- **Fixed a giant shelf**: the steel shelf scan is modelled in decimetres, so the one in the safe room stood 21 m tall and cut a huge plank across the room in front of the exit hatch (the lobby's were over 11 m). Both are now their real 1.1 x 2.1 m (`Station.SHELF_SCALE`).
- **City facades**: house fronts have pilasters, a sill course, a moulded arched doorway, arched windows with sills and broken, uneven tops.
- **Revive**: coming back in a recall pod flashes the pod's light and lifts your view from the floor; teammates see the body form out of the pod's light.

## v0.22 – rounded rooms, a lived-in station, a livelier start

- **No more box rooms.** Air-pocket chambers and the safe rooms are lined with a rounded shell (`Habitat`): straight walls up to a spring line, a barrel vault over, bulkheads at both ends with the way in cut out under the water, and frames round the outline. The shell's mesh is also its collider (smooth, nothing to catch on). The vault's faces now point into the room, so it is lit from inside instead of rendering dark.
- **Safe room** (`Station._habitat`): cream vault with teal frames and a light strip along the crown, a hydroponic rack under pink grow lamps, plants in glazed planters, a bench facing the pool, a desk with a monitor, life jackets, an extinguisher, a wet-floor sign and a rubber duck in the pool. Anti-slip tiled floor.
- **Dive Station lobby**: a timber barrel vault on glulam arches with a glazed crown strip replaces the flat steel ceiling and trusses (set a little inside the walls, so no z-fighting); light blue tiled floor; plaster walls over wood panelling. A lounge on a round rug (sofas, armchair, coffee table, TV, floor lamp, potted plants), a bronze whale on a plinth, benches by the pool, ducks bobbing in the pool. The chart table is an oval on turned pedestals, the planner stands on a round dais, life jackets moved off the records board, the logbook columns fit their board again.
- **Rounded edges everywhere**: `MeshLib.rounded_box` (exact normals, cached per size) replaces raw cubes in `BuildKit.box` and the lobby's `_block` (decks, walls and pool floors stay sharp so they tile).
- **Zone 1 start**: gulls circling over the lagoon, a dolphin pod that arcs out of the water, two channel marker buoys rocking on the swell (`SurfaceLife`, on the shared clock), a ring of coral heads round the start with five more fish schools, a turtle and a parrotfish. Logbook: gull and dolphin (43 entries).
- **Never stuck on dry land**: walking into a wall or a sofa no longer counts as being wedged (before, four seconds of it threw a diver back to a safe spot). Bots can now steer on land too (`move_override`). New `tests/prop_test.tscn` walks a diver into every solid prop of the lobby and the safe room from eight sides and checks it walks back out without help.
- **Items up close only**: the outline shows within 1.7 m and the name prompt within 2.3 m (and only for what the diver faces past 1.3 m), so loot no longer lights up from across a room.
- **Taking an item is animated**: on every peer the item lifts in a short arc, spins and shrinks into the hands of the diver who took it (`Pickup.fly_to`, from the host's remove RPC). The hand flare is a proper turned tube: striker cap with grip rings, label band, fuse end. The oxygen canister is now a proper pony bottle (yellow body, white shoulder, rubber boot, chrome valve with hand wheel), and the boat's cabin and roof have rounded edges.
- **Snag fixes**: a diver hanging on a low edge (a box in a corner, a rim) can no longer press into it, so it slides off instead of perching; pots and the whale plinth have tall round colliders; the diving tower ramp is skirted down to the deck so nobody wedges under its low end.
- Assets (Poly Haven, CC0): 3 textures and 16 models, listed in `docs/ASSET_LICENSES.md`.

## v0.21 – hazards in the original zones

- **Morays** wind up before they strike: the head draws back into the hole, jaws wide, trembling, with a hiss (0.5 s). The bite only lands on whoever is still in front of the hole when it lunges, so a quick diver can get away.
- **Jellyfish** light up as a diver drifts close (brighter, wider glow, flickering): a warning before the sting.
- **Leviathan** swims on the shared clock (every peer sees it in the same place). On a low pass its wake shoves divers close under or beside its path along its course and down, shakes the view and calls out once per pass; no damage.
- **Sentinels** sweep on the shared clock, click when they first catch sight of you (before the lock completes), and a flare in their sight draws their gaze for 6 s (each flare once): throw one past a sentinel and slip by.

## v0.20 – hazards in the other worlds

- **Kelp Forest swell** names where it comes from ("A swell is coming from the west") and the water draws back towards it for two seconds before it hits, so the push can be felt and braced for.
- **Gas pods** chain: a burst sets off the pods next to it a moment later. A lit flare thrown next to a pod sets it off from a safe distance (one-time tip).
- **Icicles and loose basalt spikes** light a ring of frost (or embers) on the floor where they will land while they crack, and a shattering one shakes its neighbours loose (two links down the line at most).
- **Volcano bombs** (Ember Rift, Caldera Heart): a glowing ring marks each landing spot from 1.2 s before the volley until the bomb lands.
- **Lava seams** breathe on the shared clock: they smoulder (2.4 m of heat over them), brighten and hiss for 1.6 s, then flare for 2.4 s (5.5 m, harder hits). Cross while they smoulder.
- **Grave lights** also keep away from a burning flare (9 m), not only from a torch aimed at them.

## v0.19 – temple trap refinement

- **Warden's levers** (`TrapLever`): a bronze lever before each run of three pendulums, each pair of crushers, each dart wall and between the two turning bars. Pulling it jams its traps for 8 s (host-stamped via `Dive.request_jam`, so every peer stops the same traps at the same moment), then it winds back for 30 s. Traps read `lever.time(t)`, a clock that stands still while jammed, so they resume without a jump. One diver can hold the way for the others and come through last. Logbook entry, a one-time tip, prompts with the wind-back countdown.
- **Dart walls** leave one row silent in every volley (the pattern changes per volley and per wall); only the side about to fire glows, and the silent row stays dark, so the safe height can be read before the volley.
- **Crushers**: glowing cracks round the landing square while the block trembles, a grinding rumble from the shaft at the start of the warning, and the slam only hurts in the landing window (swimming in under a block that already lies on the floor just shoves you out).
- **Buildup inside the temple**: deeper in the Gallery of Blades the pendulums swing wider and faster (up to +30 %), and the crushers and scalding grates on the Great Stair fire more often further down.

## v0.18 – the third road: Lake of the Dead and the Drowned Temple

- Stage 4 has a third world and stage 5 a third ending (`Biome.STAGES`, `Biome.FINALE`: abyss → city, rift → caldera, lake → temple; `Biome.lead_in` gives the way back). The planner's stage-4 button cycles Random / abyss / rift / lake.
  - **Lake of the Dead** (stage 4, `DeadLake`): the city's plan 70 m shallower (`ZoneLayout._define_lake`, `_shift`). A valley that sank long ago: a drowned forest of pale dead trees (round colliders on the big trunks), bone fields, cold green murk at 3–4 °C. In the central basin a **brine lake** lies in a bowl pressed into the floor (`ZoneLayout.dips`): a still, mirror-like surface; inside, the brine pushes divers up, burns and drains oxygen, and a strongbox lies on its floor (`BrineLake`). **Grave lights** drift in loops on the shared clock and chill and steal breath at a touch, unless the diver's lit torch faces them (`Wisp`, with a one-time tip). **Black silt** patches suck a low diver down and hold them (`SinkMud`). A whale fall (skeleton, bone-eating worms, a crate in the ribs) and a stone circle round old divers' helmets.
  - **The Drowned Temple** (stage 5 after the lake, `DrownedTemple`): the mine's closed plan mirrored and 130 m deeper, the roof following the floor (`Zone.closed_cave`), halls 20 % taller; stone courses on the walls, columns along the routes, statues on the Great Stair, braziers. An obstacle course where every trap runs on the shared clock: **swinging blades** across the Gallery of Blades (`PendulumBlade`), **crusher blocks** that slam down on the Great Stair and shove divers out from under them (no collider, so nobody is pinned; `CrusherBlock`), **scalding grates** (`Geyser.grate`), **dart walls** answering each other across the side ways (`DartWall`), two **turning bars** in the Hall of Turning (`SpinBar`), glyph plates in the Glyph Court and the Reliquary, moving pillars in the Hall of Pillars. The Core sleeps in the Sanctum at the end (the last zone, the same ending).
- Tuning: water above 24 °C now warms a diver ((t − 24) × 0.8 per second), and the Frozen Trench's warm seeps are 34 °C, so a short stop at one is a real refuge instead of only a pause in the cooling (before, nothing in the water ever gave warmth back, and the trench was a 76-second clock). Warm patches no longer raise the "cold spot" warning. The planner shows "Random" for a stage with three worlds. Lake and temple trunks/columns only collide off the middle of a passage.
- Logbook: 12 new entries (40 in all); the Dive Station's board shows them in three tighter columns. Music `music_lake` (a slow lament) and `music_temple` (a ritual pulse); ambient sounds for both.
- Tests: the smoke test builds both worlds and checks the brine, a wisp in the dark and a blade; the stuck and hole tests run with `w=lake` / `w=temple`; screenshot mode `world lake|temple`.

## v0.17 – two worlds per stage, the run chart

- **Alternating worlds** (`Biome`): stages 2–4 each have two worlds; the dive seed picks one for each (`Biome.roll`), or the host fixes them in the Dive Planner (one button per stage: Random or a world; `settings.route_picks`). Stage 5 follows stage 4: the Lost City after the abyss, the Caldera Heart after the rift. The route travels with the dive data (`data.route`, `GameState.route`), so every peer builds the same worlds and the next zone keeps it. Each world has its own look, temperature, loot, set pieces, decor, hazards, route scenes, wall glow, signs, title, goal, music and ambient sounds; a world is a `WorldBuilder` (`KelpForest`, `FrozenTrench`, `EmberRift`, `CalderaHeart`) that `Zone` asks before building its own zone pieces. The original five zones are unchanged.
  - **Kelp Forest** (stage 2): a green, dappled valley of giant kelp up to the rock roof, life everywhere (schools, a turtle, groupers, crabs), but restless: every 17 s a **swell** builds (rumble, message) and sweeps the whole zone one way; close to the floor it is much weaker (`SurgeSwell`). **Fire anemones** burn whoever brushes them (`StingerPatch`), **gas pods** swell and burst when a diver comes close, hurting and throwing everyone round them, and grow back (`GasPod`). Set pieces: a flooded research habitat in the central basin, an urchin barren, an old shrine ringed by the tallest kelp; fallen holdfasts with lost gear along the routes.
  - **Frozen Trench** (stage 3): a deep cleft under a flat polar ice shelf (its own layout, walls 80 m tall), clear water below freezing: warmth drains almost twice as fast as in the mine, so the team moves between **warm seeps** (orange bacteria, rising shimmer) and the warm air pocket; heat packs are common in the loot. **Brinicles** hang from the ice and freeze (warmth and health) whoever brushes them, with a pool of frozen brine at their foot (`Brinicle`); **great icicles** crack and drop on divers passing underneath (`IcicleFall`). A light shaft falls through the ice hole at the start; the old research drill string, a field of calved ice blocks; survey stakes and lost sleds along the way.
  - **Ember Rift** (stage 4): basalt and ash under the overhang, red-lit warm water. **Lava cracks** scald and lift whoever swims low over them (`LavaCrack`), **geysers** blast on a beat after a bubbling warning (`Geyser`), small **volcanoes** throw volleys of lava bombs that arc out and crash down (`EmberCone`, landing spots from the seed and the cycle so every peer sees the same volley). A magma lake round a volcano with a lost lander, obsidian spires, basalt column clusters.
  - **Caldera Heart** (stage 5 after the rift): inside the drowned volcano **the way goes up**: from the caldera floor at 340 m (beside a magma pool) the routes climb to the shelf at 300 m, the vent drops a little and the tunnels climb steeply to the Heart chamber at 270 m, where the Core sleeps (the last zone, the same ending). Loose basalt spikes break off over climbers (`IcicleFall.rock`), two volcanoes over the shelf, an old expedition's fixed line pinned up the chimney ledges.
- **Run chart** (`DepthGraph`, on the team-lost and ending screens and the lobby screen): bands for each zone in its world's colour with its name, every diver's depth line in their suit colour with a glow, broken at a death (skull marker, numbered when someone died more than once) and joined again at a revive (ring), the deepest point, names at the line ends; it draws itself over 2.8 s.
- Logbook: 12 new entries (fire anemone, gas pod, habitat, brinicle, icicle, drill camp, warm seep, lava crack, geyser, volcano, lander, fixed line, loose basalt). Four new music loops (`music_kelp`, `music_ice`, `music_rift`, `music_caldera`).
- The deep worlds can tint their ambient light (`Zone.ambient_tint`): the rift and the caldera glow red-orange instead of the usual deep blue. A repeated HUD message (a hazard ticking) refreshes its line instead of stacking copies. The Dive Station's logbook board shows its 28 entries in three columns.
- Tests: the stuck and hole tests take `w=<world>`; the smoke test builds each new world and checks one of its hazards; the map preview takes a world. Screenshot mode `world <id>`.

## v0.16 – gamepad, more polish

- **Gamepad**: left stick swims, right stick looks (squared response, follows the sensitivity and invert settings), A up, B down, LT or L3 sprint, X or RT use (the trigger acts once per squeeze), Y torch, LB/RB previous/next item, d-pad up marks, down drops, right shows the help, Back the map, Start the menu. In menus a gamepad press gives the first button the focus so the d-pad and A work (`GameInput._ensure_focus`, panels in group "pad_focus" first). The layout is listed under Controls, which now shows the keys in two columns so it fits a 720p screen.
- **Halcyon slates** (`StoryNote`): ten dive slates left by a lost earlier expedition, two in every zone (one in each half of the route, away from the route scenes; a slate that lands in a rock rests on its top). A small lamp on the clip blinks so they can be found in the dark. Reading one opens it on the HUD (title, text, how many have been found; Esc or Close shuts it, the game runs on) and keeps it in the profile; together they tell the Halcyon team's way down to the city. The Dive Station's logbook board shows the count. They have an RNG of their own from the seed, so nothing else in the zones moved. Screenshot mode `notes`.
- **Towing a teammate** (T, gamepad d-pad left): look at a teammate and clip a short line onto them; they are pulled to a spot just behind you (up to 7.5 m/s) while you swim 15 % slower. T again lets go; the line comes loose by itself past 7 m, when either diver dies or leaves the water. The towed diver's own peer does the pulling (`Diver.net_towed` / `net_tow_lost`), and the line is drawn on every peer from the synced state. A tip explains it when a teammate is hurt. Screenshot mode `tow`.

## v0.15 – finer details

- **Hands in first person** (`FPArms`): each glove is now a palm, four two-jointed fingers and a jointed thumb, scaled to read on screen. Through the breaststroke the wrists turn: palms out and tipped down to catch the water in the pull, turned in for the insweep, flat for the shoot and glide; the fingers close slightly while pulling (each a little out of step) and spread when relaxed. High-elbow pull (the elbow pole rises during the catch), the shoulders reach forward on the shoot, a light camera surge (FOV and pitch) on each stroke, and fast-moving hands shed a trail of bubbles. Backwards the palms push forward; at the surface they scull in a figure of eight; holding an item or the torch closes the grip; the poke points the index finger.
- **Wrists for the third-person diver** (`DiverRig`): the glove sits on its own wrist joint and turns through the same stroke (`DiverRig.wrist_pose`), so teammates see the catch and the glide.
- **Sound**: eleven new self-made sounds (`tools/gen_audio.py`): the arm stroke, footsteps, a crate lid, the moray's snap, the jellyfish zap, the leviathan's call, hull groans, rockfall, cave drips, whale song and the dive computer's low-oxygen alarm. World sounds are positional now (`Sfx.play_at`, a pool of 3D players: they fade with distance and pan): every diver's stroke and steps, crates, creatures. Each zone has its own occasional sounds around the listener (`Sfx._ambient`): whale song on the reef and in the abyss, groaning hulls among the wrecks, drips and settling rock in the mine, deep groans in the city, drips in air pockets. Below 20 % oxygen the computer beeps, faster below 10 %.
- **Music**: six self-made ambient loops (`tools/gen_music.py`, IMA-ADPCM in the game pack): the Dive Station and the menu (warm major sevenths, soft bells), the reef (airy open chords), the wrecks (minor, a low drone), the mine (cold fifths, metal pings), the abyss (a vast drone and breathing swells, almost nothing else) and the city (a Phrygian pad with temple bells). Each is built on a circular buffer so it loops without a seam; `Sfx.set_music` crossfades between them. Music has its own bus (clear under water, while effects are muffled) and its own volume option.
- **Options** (`Options`, in the main menu as a second column and in the pause menu): volume, music, mouse sensitivity (5 steps), field of view (65–100°), invert mouse Y, head motion (the stroke surge, off for comfort), fullscreen or window, V-Sync, graphics. Menus in the game now sit above the zone title and the help panel, over a dimmed view.
- **Controls** (in the options of both menus, `KeybindPanel`): every main action can be rebound (click, press the new key, Esc cancels); a key taken from another action gives that one its default back; reset to defaults. Saved as physical keys (`GameInput.set_bind`, `settings.binds`).
- **Hits read better**: the screen edge on the side a blow came from flushes red (`screen_fx` `hit_dir`, from `Diver.last_hit_dir`), and the view jolts (`Diver.shake`).
- **Tips for new divers**: one-time hints (kept in the profile, `tips`) when the moment comes: first time under water, a crate in reach, the first item, the sonar map, getting dark, cold, pressure strain, half the tank gone, a teammate short of air.
- **Life in the dark**: lurefish (`Wanderer` kind `lure`) drift low over the routes of Zones 4 and 5, near-black fish with needle teeth and a softly pulsing light on a stalk over the head, the first thing you see of them. In Zones 3–5 every moving diver stirs up glowing plankton that flares blue-green and fades behind them.
- **Marks for the team** (Q): a diver marks the spot under the crosshair (or a point ahead in open water); every peer gets it (`Dive.send_ping`, RPC) as a `PingMarker`, and the HUD's `PingLayer` draws a ring with the diver's name and the distance, through rock and at the screen edge with an arrow when it is out of view. A soft ping sounds at the spot; each diver has one mark at a time, and it fades after 9 s. The net test checks that the client's mark reaches the host.
- **Dive scooter** (new item, one per slot): held out in front with both hands, it pulls the diver where they look while E is held (9 m/s, faster than sprinting, no extra breathing) and runs on the flashlight battery (a full battery lasts 2.5 minutes of riding). Propeller and motor sound, a buzz in the hands; teammates see it in front of the rider (`DiverRig.scooting`, synced in the state flags). Found now and then in steel lockers; two wait on the Dive Station deck to try in the pool.
- **Logbook**: every kind of creature (fish shoals, parrotfish, groupers, turtles, mantas, crabs, urchins, jellyfish, morays, blind cave fish, lurefish, the leviathan, the sentinels) and the thermal vents go in the logbook the first time they are seen close up (15 entries). A message says what was written in; the board on the Dive Station's east wall lists what has been found and keeps "? ? ?" for the rest. Kept in the profile.
- Screenshot mode `logbook` (the board, the message); `scooter` (deck, held, riding in first and third person, from the side); `lure` (lurefish in the dark and in torchlight, plankton); `stroke`: ten frames through the stroke, torch, point, holding, three third-person frames; `menu`: main menu with options (English and Hungarian), pause and options in the game, a hit, a tip, a mark on and off screen.

## v0.14 – the Dive Station, more detail

- **The lobby is now indoors**: the Dive Station (`Lobby`), a closed hall of concrete and steel under roof trusses and hanging lamps, with portholes onto the sea. A tiled training pool (`shaders/pool_tile.gdshader`, caustics under the water) fills half of it, 9 m deep with a 20 m well in one corner; swim-out ramps and ladders, underwater lamps, a practice wreck (cannon, barrels, a little reef) and a chest at the bottom of the well. The tower, the seven-ring course (now in the pool), the shells (two at the bottom of the well), the bell and the Dive Planner moved inside. New furnishing: the gear wall (lockers, tank racks, wetsuits, benches with fins), an aquarium with reef growth and fish, the **records board** (deepest dive, dives, zones, best lap, highest jump, shell hunts), a big screen with the **last dive's depth chart** (`GameState.run_log` is kept in the lobby), the **endings trophy case** and a chart table of the five zones. `Zone.indoor` gives the hall lamp light instead of the sun and sky (`Atmosphere`).
- **Power cells**: every zone now hides two spare cells beyond the three the hatch needs (`Zone.CELL_SPARES`), the side camps are among the hiding places, and a faint column of light rises over each cell so it can be spotted from afar.
- **Detail layer for every zone** (`ZoneDetail`, after the decor): scanned rock outcrops set into the foot of the gorge walls; glowing growth on the walls of Zones 2–5 (clusters of luminous dots, some with their own faint light) so the walls read in the dark; and small scenes along the routes: a lost anchor and chain or crushed fish traps on the reef, broken masts with their yards and rigging among the wrecks, pit props and lengths of track in the mine, tube-worm fields and whale falls in the abyss, fallen columns and glyph stones in the city.
- Fix: two multimeshes in Zone 1 were filled past their instance count.
- Screenshot modes `route` (four views along each zone's main route) and `detail` (the detail scenes); `lobby` shows the hall.

## v0.13 – longer zones

- **Longer, more detailed zones**: every layout is stretched 1.32× along its length (`ZoneLayout.STRETCH`, map now 815 m long), so the gorges, approaches and tunnels between the set pieces are about a third longer; decoration, hazards and loot scale with it (`Zone.DENSITY`). Each zone gets two more dead ends (`ZoneLayout._side_branches`: a gully off each route to a small basin, placed clear of the rest of the network) with a lost diver's camp at the end: a beacon, a guide line back to the route, scattered gear, fish and a case or strongbox (`Zone._build_side_camps`). Eight pearls per zone instead of six. Junctions and tunnel ends keep their drawn shape (points near a basin and the two end points of each tunnel move with the basin). The hole test now follows Zone 3's deep floors and skips columns where the floor meets the roof. Screenshot mode `camps`.

## v0.12 – the lobby

- **Lobby** (`Lobby`, zone_index 0): solo and hosting start in a sunny bay on an island; players who join land there too. A wooden pier runs from the beach into a shallow lagoon with a reef across its mouth, the dive boat moored alongside, parasols and loungers, a fire ring, dune plants, crabs and fish. Nobody can drown, freeze or get the bends there.
- **Dive Planner** (`LobbyConsole`) on the pier: the host picks the difficulty and the start zone (each with a short description) and starts the dive for everyone (`Main.host_start_dive`); other players see the team and wait. End screens and the pause menu have *Back to the lobby* for the host (`Main.host_to_lobby`).
- **Things to do**: a diving tower with a low and a high board (the splash meter reads the jump height, best kept in the profile), a seven-ring swim course with a lap timer and best lap, eight shells hidden on the lagoon floor (each player finds their own), and a ship's bell everyone hears (`LobbyBell`, RPC). New sound: `bell` (tools/gen_audio.py).
- Tests: the smoke test starts in the lobby and checks the pier, the boards and splash meter, the ring lap, shells, no drowning, the bell, the planner and the launch; the net test gathers host and client in the lobby, rings the bell across and launches together. Screenshot mode `lobby`.

## v0.11.1 – Windows installer, run statistics, Zone 5 polish

- **Installer**: `tools/build_installer.sh` builds `DEEP_Setup_<ver>.exe` (NSIS, per-user install, Start menu/desktop shortcuts, uninstaller, English/Hungarian) and the small `DEEP_Update_<ver>.exe` that only replaces the game pack. The game is split into `DEEP.exe`, `DEEP.pck` (code, scenes, locale, audio, ~2 MB) and `DEEP_assets.pck` (scanned textures and models), which `GameState._init` mounts before anything loads. ARM textures import at 512 px. Setup ~163 MB (the old zip was 205 MB), update ~2 MB.
- **Run statistics**: every peer samples each diver's depth every 2 s over the whole run (`Dive.sample_log` into `GameState.run_log`; the log carries over zone changes and resets on a new run). The team-lost screen and the ending screen show the run time, the team's deepest point and zone, a depth-over-time graph per diver (`DepthGraph`: zone changes, deaths as red crosses, the deepest point) and a row per diver (deepest, distance swum, lost where and when / came back).
- **Zone 5 polish**: sentinel gaze is a soft additive cone (`shaders/beam.gdshader`) starting at the eye; the Core's light column uses it too; the city is brighter, lamps reach further, paving sits on the ground without boulders on it, and facades only stand against real walls.

## v0.11 – Zone 5 "The Lost City" and the ending

- **Zone 5 – The Lost City**, map "Drowned Plaza" (270–330 m, `ZoneLayout._define_z5`, `LostCity`): a drowned city of pale stone (CC0 sandstone textures) under a dome of rock. Its streets are still lit by glyph lamps, and house fronts are carved into the canyon walls.
  - Arrival below the old **city gate**: two pylons and a lintel carved with glowing glyphs; the start pack is beside the landing spot.
  - **Aqueduct** (narrow route): piers and arches along the passage, some spans fallen.
  - **Grand Avenue** (wide route, air pocket): paving, colonnades, glyph lamps and three **sentinels** (`Sentinel`). Each statue's head sweeps a pale beam along the street; a diver who stays in it for about a second is marked (the beam turns red) and struck: 22 damage and a hard push. Columns and statues block its line of sight.
  - **Drowned Plaza** (centre): paving, a ring of columns, a stepped obelisk with glyphs, the head of a fallen colossus with faintly glowing eyes, and the old diving bell.
  - **Sunken Temple** (side): a stepped pyramid with a dark doorway and a shrine on top that holds its treasure; burst plates on the way to the door.
  - **Hall of Pillars** (dead end): square pillars that sink into the floor and rise again in a slow wave (`ShiftingPillar`).
  - **Glyph Garden** (dead end): two rings of **burst plates** (`GlyphTrap`). Their glyphs fill with light for two seconds, then a ring of force throws divers up (16 damage). The rings fire in turn, so a careful diver can reach the strongbox on the altar. Plates and pillars run on the shared dive clock, so every peer sees the same timing.
  - **The Well** and the two tunnels lead to the **Core Vault**. The safe room is the vault's antechamber; the Core sleeps under the silt in a ring of monoliths.
- **The ending:** powering the vault (3 cells) wakes the Core. It rises from its cradle, spins and throws a column of light up into the dome. Once the team gathers in the vault, the dive ends with "The Heart of the City". The ending depends on whether every diver made it (two variants). Endings are collectible: the profile remembers which ones were seen, and the end screen shows how many were found.
- Zone 4's hatch leads down to Zone 5, and the menu's start zone goes up to 5.
- Tests: smoke covers the descent to Zone 5 (sentinel strike, burst plate, moving pillar, waking the Core, the ending and its record); stuck and hole tests take `z5`; screenshots have a `zone5` mode.

## v0.10.1 – Zone 4 tuning

- The descent sphere has a work light, and two lines of green guide beacons lead from it towards both routes.
- Thermal vents glow: hot seams of mineral run up the chimneys, the throat light is brighter and reaches further, and orange sparks rise in the plume, so you can see where it burns.
- The leviathans have pale eyes, a glowing lure and larger photophores. A cold blue light under the head lights up the water as one passes, and its dives come lower.
- Mimics have a tell: now and then a thin stream of bubbles leaks from the seam of the lid.
- The screenshots' `zone4` mode adds the beacons, a mimic (one is placed if the seed rolled none) and a close pass of the leviathan.
- Two CC0 sandstone textures from Poly Haven, for the next zone.

## v0.10 – Zone 4 "Midnight Abyss"

- **Zone 4 – Midnight Abyss** (200–260 m, `ZoneLayout._define_z4`, `MidnightAbyss`): open black water under a high rock ceiling, with no daylight left. The land outside the routes lies 130 m lower here, so only the deep cliffs show. Pressure strain builds from 160 m, the water cools from 4 to 2.5 °C and the deep-blue fog swallows the flashlight.
  - Arrival in a lowered **descent sphere** with a spotlight; the start pack sits beside it.
  - The **lost submersible** in the great basin: a wrecked deep sub, the old diving bell with an air pocket, a power cell and crates.
  - **Thermal vents** (`ThermalVent`): black smokers along the wide route and a vent mound by the ruins. Their black plume scalds divers who swim through it (9 damage every half second), but the warm water around them eases the cold.
  - The **black reef** (dark branching coral with glowing tips) and a **brine pool**, a lake under the sea with a glowing shore.
  - **Leviathans** (`Leviathan`): two 40 m shapes circle far out over the great basin, seen mainly by their lights.
  - **Mimics**: some heavy crates are alive (40%). Opening one makes its lid snap open on teeth; it bites everyone within 2.6 m (30 damage) and holds only a pearl. A mimic shows no gold glow, and its lid breathes slowly while it waits.
  - Red jellyfish, basalt rock, deeper loot tables.
- Zone 3's hatch leads down to Zone 4, and the menu's start zone goes up to 4. After Zone 4 the completion screen says that Zone 5 comes in a later build.
- Tests: smoke covers the descent to Zone 4 (vents scald, mimics bite, cold, strain); stuck and hole tests take `z4`; screenshots have a `zone4` mode. A flaky smoke pickup check, where a diver stood in the crate's own drop spot, is fixed.

## v0.9.1 – Zone 3 tuning

- **Silt-out** (`SiltCloud`): in the caves, racing along close to the floor (sprinting or swimming fast within about 1.8 m of it) kicks up brown silt clouds that hang for about 12 s and thicken the murk for anyone inside them. Every peer stirs the clouds from the synced sprint flag, so the whole team sees the same murk: lead slowly, or blind the divers behind you.
- **Glow worms** hang on threads from the passage roofs, a faint starry sky in the dark.
- The Crystal Grotto's pillar is a bundle of crystals grown together, with clusters at its foot and short ones hanging from the roof.
- Divers arrive facing the way on (`Zone.spawn_yaw`) instead of a wall.
- Darker, clearer cave water (`Zone.fog_scale`); the deep basins are flatter so their rims no longer rise into walls between the passages.

## v0.9 – Zone 3 "Cavern Depths"

- **Zone 3 – Cavern Depths**, map "Flooded Mine" (130–190 m, `ZoneLayout._define_z3`, `CavernDepths`): a closed cave system. The rock roof follows the floor (`ZoneLayout.headroom`, `RockRoof.follow`), so the passages are low and tight (about 8 m) and only the caverns open up; the roof is pushed up over the air pockets. Dark, with a green-black water colour, and cold (7 → 4.5 °C), so heat packs matter.
  - Arrival in the old **mine lift**: a timber-and-iron cage with a caged lamp, its cable running up into the shaft; the start pack rode down in it.
  - **Mine Gallery** (narrow route): timber sets every few metres (round colliders on the posts), rails on sleepers, hanging lamps, ore carts.
  - **Crystal Rift** (wider route with ledges and the air pocket): glowing crystal clusters along the walls.
  - **Crystal Grotto** (the great cavern): giant cyan, violet and green crystal clusters that light the cave, a crystal pillar from floor to roof, the old rescue bell, pale cave fish.
  - Side caverns: the **Bone Hall** (the skeleton of a giant: spine, ribs to swim between, a huge skull), the **Collapsed Shaft** (caved-in timbers, a tipped cart, rubble) and the **Warm Springs** (mineral chimneys, glowing mats, bubbles, warm water that eases the cold).
  - The **Shaft** (160–186 m), the two tunnels and the deep cavern with the safe room (190 m).
  - Stalagmites, glowing cave fungus, mine debris, pale crabs and cave fish; pale green jellyfish, more morays in the walls; miners' lockers with more batteries and heat packs.
- Zone 2's hatch now leads down to Zone 3 (the menu's start zone goes up to 3).
- **Polish:** the moray's mouth is dark inside (no longer pink); the wetsuit legs have seams, a thigh pocket and a treaded knee pad; reef fish have more natural, less saturated colours.
- Tests: smoke covers the descent to Zone 3 (roof, warm springs, pockets cleared by the roof); stuck and hole tests take `z3`; screenshots have a `zone3` mode.

## v0.8.1 – first-person body and fish polish

- **Looking down in first person** shows your two legs and the big fins below you: the chest, vest and tank (which hung into the view as dark blocks) are hidden in first person, and the body hangs upright when you stay still.
- **Fish:** smoother bodies, a darker back and pale belly, soft-edged bands, a gill cover line, gold eyes.
- Screenshots: `creatures` also renders every fish kind side by side and a current; `fp` adds side views of your own body.

## v0.8 – no surface at depth, the world above the sea, held items, start packs, creatures

- **No surface at depth** (`RockRoof`): Zone 2 lies entirely under a rock overhang (about 34 m down), and Zone 1's Deep Cenote is a cavern under a rock dome, so nobody can swim up, walk over the land and drop in at the end. The roofs are collision meshes; the hole test checks them.
- **Sea surface** (`shaders/sea_surface.gdshader`): Gerstner swell plus fine ripples, refraction of the sea floor, colour absorbed with depth (turquoise over sand, deep blue over drop-offs), sky reflection and sun glitter, foam where waves lap at rocks, beach and hull. From below: a rippling Snell's window with the sun in it, a dim mirror outside it.
- **The world above the sea** (`Shore`, Zone 1): scanned coastal cliffs, boulders at the waterline, scrub, ferns and quiver trees on the land, driftwood on the beaches, a dry-grass ground layer, wet sand along the waterline, and a **lighthouse** on the headland by the boat whose lantern and sweeping beam light up at dusk.
- **World border:** past the map edge the coast rears up into a steep cliff, too steep to walk, so the invisible walls behind it are never reached.
- **Currents** (`WaterCurrent`): long soft streaks that follow the flow and wander with turbulence, plus silt and plankton swept along (they used to be small grey sticks).
- **Start pack:** nobody starts with oxygen in the bag. Before every zone there is a **supply case** (on the boat's deck in Zone 1, in the drop cage in Zone 2) holding a few items scaled to the team (`Dive.supply_for`: an oxygen canister per diver, flares or batteries and heat packs, a medkit for 3+).
- **Held items:** 1–5 takes the item in hand (it shows in first person); E uses it with its own animation (canister to the regulator, battery into the lamp, heat pack cracked and tucked in, medkit, flare struck); the hotbar shows the item in hand.
- **Aim:** looking at something only shows its name, and the thing gets an outline when it is within reach (2.6 m).
- **Own body in first person:** looking down shows your legs and big fins; swimming backwards uses a frog back-kick and the body turns with the view.
- **Fewer plain boxes:** safe room fittings (heater, oxygen station, workbenches, shelves), chambers clad in scanned rock, the air bell shelf made of boulders, broken walls in the ruins.
- **Creatures:** the moray lives in a lair of scanned rocks, has dark mottled skin, a slim head with small eyes and teeth, a continuous fin, watches divers that come close, breathes with its jaws and lunges with them wide open. Translucent jellyfish with gonads, radial canals, frilly oral arms and fine tentacles. Long-spined banded urchins.

## v0.7 – Zone 2 "Twilight Wrecks", descending, crate tiers

- **Multi-zone run:** finishing a zone gives the host a **Descend** button; the team goes on to the next zone with their bags (minus power cells) and the dive timer. The main menu has a **start zone** option (Zone 1 or 2).
- **Zone 2 – Twilight Wrecks** (66–126 m, `ZoneLayout._define_z2`, `TwilightWrecks`, `Wrecks`): no daylight and cold water (10 → 7.5 °C).
  - Arrival in a **drop cage** with a lamp on a cable.
  - **Freighter Graveyard:** a cargo ship broken in two (bow and stern halves you can swim into, bridge and funnel), spilled shipping containers and a diving bell.
  - **Container Terraces** (stacks and open containers) and the **Hull Run** route.
  - Side areas: the **Ferry** on its side (holed hull, decks), the **Anchor Field** (huge anchors and chain) and the **Cold Seep** (bacterial mats, tube worms, mussels, methane bubbles; near-freezing water chills divers fast).
  - The **Drop** (sinkhole, 94–120 m), the two tunnels (one through a rusted pipeline) and the **Abyssal Cenote** (124 m) with the safe room.
  - Violet jellyfish, more morays and urchins; more batteries and heat packs in the loot.
- **The way down is veiled** (`DepthVeil`): in every final basin a shaft under a grate is hidden by a thick cloud of silt. When the team powers the hatch, a sonar beacon fires (deep ping, a ring of light sweeping through the water), the silt settles, the shaft lights up and a **title card** shows the next zone's name. Every zone also opens with its own title card, and arriving in a deeper zone stirs up silt that settles over a few seconds.
- **Four crate tiers** (`LootCrate`), each with its own model, lock and opening:
  - wooden crate (common supplies);
  - rusty steel locker (more supplies, coins);
  - yellow **diver's case** (rare: medkits, batteries, oxygen; two side latches);
  - iron-bound **captain's strongbox** (rarest: relics, coins, pearls; a padlock that falls off, a golden glow). The landmark treasure chests are strongboxes now.
- **Animated opening:** the lock gives (hasp flips, latches snap, padlock drops), the crate shudders, air and silt hiss out of the seam, then the lid swings up past its stop and settles. The contents float up out of the crate one by one once the lid is up (host-timed, synced).
- Tests: the stuck and hole tests take `z2` to check Zone 2; the smoke test covers the descent, Zone 2, crate tiers, the opening delay and the silt veil.

## v0.6 – first person, remains, spirits and the recall pod

- **First person only** while alive (the V toggle and the camera option are gone).
- **Death:** the diver's remains (a skeleton with tank, fins, mask and suit tatters in their colour) settle on the floor where they died and stay for the dive; everything in their bag scatters around them, so power cells are never lost.
- **Spirits:** a fallen diver follows a living teammate with an orbit camera (mouse looks around, left click switches teammate). The others see them as a translucent, glowing **mermaid** (`GhostMermaid`, `shaders/ghost.gdshader`) at the spirit's camera, i.e. opposite to where the spirit looks, facing the teammate it follows.
- **Recall pod** (`ReviveStation`) in every safe room: a living diver presses E, the pod charges for 3 s and every fallen teammate comes back inside it with full oxygen. The old medkit revive is gone.
- **Loot crates** (`LootCrate`): supplies are no longer scattered loose on the floor. About 25 sunken crates per dive, a few at every landmark and more along the routes: weathered **wooden crates** (2–3 items: oxygen, batteries, heat packs, flares) and **rusty steel lockers** (3–4 items, more medkits and coins). A trickle of trapped air rises from every closed crate so they are easy to spot; E opens the lid with a puff of silt and the contents pop out as pickups, so each diver takes only what fits the bag. Opening is host-authoritative and synced (late joiners see opened crates open). Only pearls still lie in the open.
- **No world edge:** the terrain continues 30 m past the map and then climbs into distant hills and ridges all around (`Zone.ground_height`, `_build_backdrop`), so the surface and aerial views show a coastline with hills instead of a cut-off table; invisible walls stop divers 26 m out.
- **Sonar map fix:** the map panel was created with zero size and only its title showed; it now fills the screen (checked by the smoke test).
- **New HUD:** a wrist **dive computer** bottom left (`DiveComputer`: oxygen ring gauge that turns amber and pulses red, large depth readout with max depth and ascent/descent arrow, segmented bars for stamina, health, warmth, strain and light), a **compass tape** at the top (`CompassBar`: heading, teammates, and the safe room with its distance once found on the sonar map), and framed panels for objective and team (hidden when solo).
- **Breathing bubbles in first person:** two streams rise past the lower corners of the view while breathing out (they used to start behind the camera and were never seen).
- **No holes out of the world:** tunnel ends used to stop under the sinkhole and cenote floors, so a diver could swim out of the open tube end into the void under the map. Each tunnel now runs on until it comes out above the floor, tube walls standing clear above the ground are trimmed so the mouth opens into the basin, and the portal rocks sit where the tunnel enters the ground. `tests/hole_test.tscn -- <seed>` casts rays in 37 directions from about 6000 points in the water and fails if any escapes the level.

## v0.5 – a real level, inventory, no getting stuck

- **New Zone 1 map** (`ZoneLayout`, from the seed, mirrored at random): flooded gorges and basins cut into land that rises above the sea, so cliffs are the natural boundary everywhere.
  - Lagoon start → two routes: the narrow, winding **Kelp Gorge** and the wide, stepped **Reef Terraces** (air pocket, cross-currents).
  - Side dead ends: **Kelp Hollow**, **Coral Garden**, **Station Ruins**.
  - **Wreck Basin** with the sunken ship and an old **diving bell** with trapped air.
  - **Sinkhole** from 30 to 56 m with a spiral ledge.
  - Two real 3D **cave tunnels** (`Caves`): a long dark one with an **air bell** halfway, and a short, tight one with a strong current against you. Cave lines with arrows point the way.
  - The **Deep Cenote** (60 m) with the safe room.
- **Objective:** the safe-room hatch needs **3 power cells**, hidden in 3 of 6 side locations (different every seed). The count is team-wide.
- **Treasure** (relics, coins, pearls) is carried in the bag and only counts once it reaches a safe room.
- **Inventory:** 5 slots, survival items stack to 3, hotbar with icons rendered from the item models; keys 1–5 use, mouse wheel selects, G drops. New items: flare (thrown light), coins, power cell.
- **Moray eels** lunge from holes in the walls; **signposts** at the junctions.
- **Swimming:** slow breaststroke (about 2.6 s per stroke when cruising) with a long glide, slower kicks; **breathing bubbles** in bursts timed to the regulator sound.
- **Anti-stuck:** round convex colliders on rocks (small stones do not collide), automatic escape push and return to the last safe spot when wedged, a pause-menu "I'm stuck" button, and `tests/stuck_test.tscn` (a bot swims both routes and both tunnels, pushes into 30 walls and gets wedged on purpose). Terrain near the caves is refined so tunnel mouths have no lips, and overlapping current boxes no longer add up.
- **Sonar map (M):** fog of war that clears around every diver, tunnels in orange, divers and the safe room marked.
- Dev tool: `tests/cave_probe.tscn -- <seed>` casts a capsule along each tunnel and reports what blocks it.

## v0.4 – semi-realistic look (CC0 scanned assets)

- **Scanned assets from Poly Haven (CC0)** in `assets/ph/`, fetched by `tools/fetch_assets.py` and listed in `docs/ASSET_LICENSES.md`: PBR textures, rocks and boulders, a sunken sailing ship, crates, barrels, cannons, a treasure chest, a buoy, conch shells, station props and a photographed sky.
- **Terrain:** twice the mesh resolution, smooth normals, new `shaders/terrain.gdshader` blending scanned sand, coral gravel, rock face and mossy rock by slope, depth and noise (triplanar on the walls), with caustics.
- **Lighting:** HDRI sky, ACES tonemapping, soft-light bloom, colour adjustment, SSIL on High.
- **Wreck:** a sunken three-master heeled over on the canyon floor (sails gone, darkened), with spilled cargo; loot lies beside it.
- **Props and items:** scanned buoy, safe room furniture (generator, radio, tool chest, gas bottles, caged lamps, pipe bundles) on concrete and steel; pickups use scanned models with a soft glow.
- **Detail shading:** procedural meshes (boat, station, corals, diver suits) get scanned texture detail and normal maps through the shared world shader.
- **Hungarian text rewritten** to read naturally.

## v0.3 – detailed art pass

- **Diver character rebuilt** (`scripts/player/diver_parts.gd`): smooth lofted body with two-tone suit panels, front zip and collar; buoyancy vest with pockets, shoulder straps, chest strap and inflator hose; weight belt with lead blocks; tank with bands, label, valve and first stage; primary hose to the mouth, yellow spare regulator on the chest, pressure gauge on the hip; dive knife on the right thigh; hood with crest, full-face mask with frame, strap and regulator; a face with eyes behind the glass; gloves with fingers and thumbs; booties, foot pockets and blade fins with rails; wrist torch and dive computer.
- **First-person arms** use the same suit panels, cuffs and gloves with fingers; the wrist torch has grip bands.
- **Sea life** (`scripts/world/sea_life.gd`, `shaders/creature.gdshader`, `shaders/jelly.gdshader`): seven fish species with lofted bodies, fins, eyes and patterns, swimming with a body wave and scattering from divers; sea turtles, a manta ray, parrotfish and groupers gliding on long paths; crabs that scuttle away; starfish; anemones; translucent pulsing jellyfish with tentacles and a faint glow; spiny urchins.
- **Reef:** staghorn, brain and table corals, sea fans, tube sponges, swaying seagrass meadows and kelp forests with bladders, mossy faceted rocks (all procedural, painted with vertex colours, swaying in the current).
- **Vessels** (`scripts/world/vessels.gd`): a proper dive boat (shaped hull with antifouling and waterline stripe, teak deck, cabin with windows, rails, radar mast, dive ladder and platform, tank rack, life ring) and a detailed harbor wreck (torn hull you can swim into, exposed ribs, broken deck, wheelhouse frame, portholes, fallen mast and rigging, spilled crates and barrels, anchor and chain, rust, algae and barnacles). The wreck hides four items inside.
- **Safe room** dressed as a research outpost: wall ribs, ceiling beams, pipes with flanges and a valve wheel, caged lamps, floor plates, hazard stripes, ladders into the pool, crates, a spare-tank rack and wall monitors.

## v0.2 – co-op, first-person arms, visual upgrade

- **Main menu** over a live underwater scene: name, solo dive, host co-op, join by IP, difficulty, graphics (High/Low), volume, language, quit; the saved profile (coins, deepest dive, dives, zones completed).
- **Co-op multiplayer, 1–6 divers** (GDD 11): peer-hosted over UDP port 24680 (ENet). Friends can join a running dive. Each diver is simulated by its owner and smoothed on the others' screens; the host decides who gets an item and when the zone is complete. Name tags above teammates and a team list on the HUD (oxygen, health, depth).
- **Co-op actions:** E on a teammate shares 20% oxygen (reviving moved to the recall pod in v0.6). The exit hatch only opens when every living diver is in the safe room.
- **Death and spectating** (GDD 3): a downed diver watches a teammate (left click switches). When the whole team is down, the host restarts the dive (same or new layout); the others follow.
- **First-person arms:** gloved hands that swim breaststroke, scull at the surface, swing when walking, reach when interacting; the left wrist carries the torch and a dive computer showing depth and oxygen (turns red when low).
- **Animated diver model:** hood, full-face mask, regulator and hose, vest, weight belt, tank with valve, fins; flutter kicks and strokes when swimming, treading water at the surface, walking on land, limp when down.
- **Visual upgrade:** one world shader for all surfaces with procedural detail and bump mapping (sand ripples, rock strata), animated caustics in the sunlit shallows, wavy sea surface that glows from below, soft sun shafts, marine snow, volumetric fog so the flashlight beam is visible in the dark, SSAO. Graphics "Low" turns the expensive parts off.
- **Sound:** all sounds generated by `tools/gen_audio.py` (no third-party audio): underwater and surface ambience, a deep drone that grows with depth, regulator breathing with bubbles (faster when sprinting), heartbeat on low oxygen or health, and effects for pickups, coins, damage, splashes, the mask, the torch, oxygen and the hatch. The whole mix is muffled under water.
- **Profile:** coins are banked when the zone is completed; the deepest dive is always saved.
- **Tests:** smoke test (solo flow, 23 checks) and a two-process network test (host + client) run in CI before the Windows build.

## v0.1 – "Coral Canyon" (Zone 1, single player)

- **Zone 1 map, seed-generated** (GDD 4): a ~400 m canyon from a sunny shore down to ~60 m. Terrain, coral, kelp, rocks, glowing plants, fish, hazards and loot all come from the dive seed (shown on the HUD).
- **Hand-designed modules** placed by the generator: dive boat and buoy, an air-pocket dome, a sunken harbor wreck (side route), the safe room, guide beacons, two cross-currents.
- **Air pockets and the mask** (5.3), **safe room** (5.6), **survival stats** (5: oxygen, stamina, health, warmth, light pressure strain, flashlight battery), **day cycle in Zone 1**, **darkness with depth**, **jellyfish, sea urchins, currents**, **items** (oxygen canister, battery, warming pack, medkit, pearls and relics for coins), **camera** (first person since v0.6), **four difficulties**, **EN/HU localization**.

## Not built yet

Proximity voice chat, Steam lobbies and invites, carrying a teammate, tying off ropes, the submarine lobby, the shop, XP and gear levels, alternative layouts for the first stage, creatures that hunt, chaos items, the radio operator, the remaining languages (de, es, it, ru, pl), the checkpoint item.
