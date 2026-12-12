# Build status

What exists in the game today, mapped to the GDD. Update this file with every feature.

## Prototype 1 – "Coral Canyon" (Zone 1, single player)

Built:

- **Zone 1 map, seed-generated** (GDD 4): a ~400 m canyon from a sunny shore down to ~60 m. The terrain, its meander, coral gardens, kelp, rocks, bioluminescent plants, fish schools, hazards and loot all come from the dive seed, so a seed always reproduces the same layout. The seed is shown on the HUD.
- **Hand-designed modules** placed by the generator: dive boat and buoy at the start, an air-pocket dome, a sunken harbor wreck with better loot (side route), the safe room at the end, guide beacons along the main route, two cross-currents.
- **Air pockets and the mask** (5.3): enter through an underwater opening, surface inside, the mask comes off automatically, oxygen refills, Space climbs out onto the dry ledge.
- **Safe room** (5.6): warm, oxygen refills quickly, health regenerates; refill station, heater, benches, storage shelf, checkpoint pedestal (placeholder), and the exit hatch that completes the zone.
- **Survival stats** (5): oxygen (drains faster when sprinting and under strain; drowning damage at zero), stamina (sprint; exhaustion), health, warmth (water temperature falls with depth and depends on the time of day; cold slows stamina recovery and finally hurts), light pressure strain (fills deep down and on fast ascents; blur/sway; never kills), flashlight battery (flickers when low).
- **Day cycle in Zone 1** (4): 24-minute day; sun, sky, underwater brightness and surface water temperature follow it.
- **Darkness with depth** (5.7, 13): fog colour, density and ambient light shift from turquoise to deep navy; the flashlight matters at the bottom.
- **Hazards and creatures** (8): drifting jellyfish (sting + knock-back), sea urchins, currents.
- **Loot and items** (6): oxygen canisters, batteries, warming packs, medkits (inventory, keys 1–4), pearls and relics (coins).
- **Camera** (14): third person by default, first person with V (saved in settings).
- **Difficulty** (10): Easy / Normal / Hard / Extreme multipliers for oxygen, cold, strain and damage (pause menu).
- **Death and retry** (3): death screen with cause; retry the same layout or start a new one.
- **Localization** (16): all text in `locale/en.json` and `locale/hu.json`; F1 switches language live. The system language is used on first start.
- **Automated smoke test** and **Windows build** in CI.

Not built yet (next candidates): multiplayer (host/join, 2–6 divers), spectating and revive, the submarine lobby, money/XP persistence and the shop, gear levels, Zones 2–5 and alternative maps, vehicles, sound and music, chaos items, story logs, the remaining languages (de, es, it, ru, pl), controller support, Steam integration.
