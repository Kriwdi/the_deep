# Build status

What exists in the game today, mapped to the GDD. Update this file with every feature.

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
- **Co-op actions:** E on a teammate shares 20% oxygen; E on a downed teammate revives them with a medkit. The exit hatch only opens when every living diver is in the safe room.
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
- **Air pockets and the mask** (5.3), **safe room** (5.6), **survival stats** (5: oxygen, stamina, health, warmth, light pressure strain, flashlight battery), **day cycle in Zone 1**, **darkness with depth**, **jellyfish, sea urchins, currents**, **items** (oxygen canister, battery, warming pack, medkit, pearls and relics for coins), **camera** (third person, V for first person), **four difficulties**, **EN/HU localization**.

## Not built yet

Proximity voice chat, Steam lobbies and invites, carrying a teammate, rope and towing, the submarine lobby, the shop, XP and gear levels, Zones 2–5 and alternative maps, vehicles, creatures that hunt, chaos items, story logs and the radio operator, music, the remaining languages (de, es, it, ru, pl), controller support, the checkpoint item.
