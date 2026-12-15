# DEEP – Game Design Document (v0.2)

Working title: DEEP · Concept: Kriwdi · Drafted with Claude · v0.1 15 November 2026, v0.2 12 December 2026

**Purpose of this document.** This is the single source of truth for the concept of DEEP, so that it can be handed to Claude (or another developer) at any time and development can start from it without re-discussing the basics. Items marked **[Decided]** were stated by the project owner. Items marked **[Proposed]** are Claude's suggestions to fill gaps; they can be changed freely. Items marked **[To confirm]** are open questions.

The project owner has no prior game-development experience, so all implementation is intended to be done by Claude. No development roadmap is included on purpose.

**Changes in v0.2:** engine (Godot 4) and camera are now decided; see sections 14 and 17. **v0.6:** the camera is first person only while alive; fallen divers watch as spirits (see section 3). **v0.8:** below the shallows there is no open surface (deep zones lie under a rock overhang, the cenote is a cavern); every zone starts with a small team supply pack scaled to the player count instead of free oxygen in the bag; items are taken in hand with 1–5 and used with E. **v0.9:** Zone 3 (Cavern Depths, map "Flooded Mine") is a closed cave whose roof follows the floor; low passages open into caverns. **v0.10:** Zone 4 (Midnight Abyss) is open black water under a high ceiling, with thermal vents, mimic crates and distant leviathans. **v0.11:** Zone 5 (The Lost City) ends the dive: sentinel statues, burst plates and shifting pillars guard a drowned city, and waking its Core plays the ending (two variants so far, by whether everyone survived). What is already built is tracked in `docs/STATUS.md`, not here.

## 1. Vision

DEEP is a co-op survival-dive game in the spirit of the "suffer together with friends" genre. A team of up to six divers must descend as deep as possible through a chain of zones, managing oxygen, cold, light and each other, until they reach a lost civilization at the bottom of the sea. The tone mixes funny chaos and creeping dread: slapstick teamwork and ridiculous gear on the surface of the experience, giant shadows and lies in the dark underneath.

### Design pillars

- **Deeper is the goal.** Every run is a single descent; depth is the score, the story and the progression.
- **Together or not at all.** Co-op for 1–6 players is the core, but the game is fully playable solo.
- **Fun over realism.** Diving physics and decompression are simplified so that the game never feels like a simulator.
- **Dark gets scarier.** Light, sound and the creatures change the deeper the team goes.
- **Quality and variety.** Handcrafted detail and procedural variety together, so that no two dives feel the same.

## 2. Scope and Platform

- Platform [Decided]: Windows PC only (.exe build, Steam release possible).
- Players [Decided]: single player and multiplayer, maximum 6 players per session.
- Voice chat [Decided]: proximity voice chat, optional (can be switched off; the game must be fully playable without it).
- Price target [Decided]: approximately 5–10 EUR on Steam.
- Visual style [Decided]: stylized, PEAK-like look (clean low-poly or simple stylized 3D, readable silhouettes, bright colors in the shallows), but with fully original names, characters, logos, art and sounds.
- Legal [Decided]: no use of the name, characters, logo, assets or exact visual identity of PEAK or any other game. Only the general game idea is reused. All assets must be self-made or have a license that allows commercial use. See section 15.

## 3. Run Structure

A dive (run) is one continuous attempt to descend through five zones. If the team reaches the end of the last zone, the ending scene plays. [Decided]: a dive is always a single run; deeper is better.

[Proposed] run flow:

1. Lobby: the team gathers inside the submarine (section 12), chooses the difficulty, the loadout and any unlocked map variants, then launches.
2. Zone 1 to Zone 5: each zone is one level. In each zone the team must travel from the entry point to the exit (a descent shaft, trench or cave opening) which leads to the next zone.
3. Safe room: between every two zones is a calm area (section 5.6) where nobody has to care about oxygen.
4. Ending: after the last zone the ending scene plays; the variant depends on progress (section 12.3).
5. Back to the lobby: earnings and XP are paid out, and unlocks can be bought.

### Death and failure [Decided]

- If a player dies, they become a spectator and can watch their teammates, like in PEAK.
- If the whole team dies, the dive restarts from the beginning (Zone 1).
- A rare checkpoint item can be found and used. If the team wipes, they can restart from the checkpoint instead of the beginning. [Proposed]: the checkpoint item is single-use, expensive or rare, and is placed at the start of a safe room.
- [Decided, v0.6] A fallen diver leaves remains (a skeleton with gear) where they died, and their items scatter around it. Their spirit follows a living teammate with a third-person orbit camera (left click: next teammate) and is seen by the others as a translucent mermaid floating where the spirit's view comes from, facing the teammate. Every phase ends in a safe room with a **recall pod**, where the living call every fallen teammate back.

## 4. Zones and Maps

[Decided] There are about 5 zones to reach the ending. Each zone has 2–3 alternative maps (for a total of roughly 15–20 maps), plus ending scenes. Maps are a mix of handcrafted and generated content, with an emphasis on quality, detail, creativity and variety [Decided]. New maps can be unlocked with money (section 9).

Interpretation [To confirm]: in a dive, the game picks one map per zone from the variants the host has unlocked (random or chosen in the lobby). A new map therefore means a new variant of a zone, as well as, over time, entirely new locations.

### Zone overview [Proposed]

| Zone | Working name | Mood | Main hazards | Example maps |
|---|---|---|---|---|
| 1 | Sunlit Shallows | Bright, funny, tutorial-like | Currents, jellyfish, sea urchins, day cycle | Coral Garden, Kelp Maze, Harbor Wreck |
| 2 | Twilight Wrecks | Colorful but fading light | Sunken ships, cold patches, eels, narrow hulls | Cargo Graveyard, Sunken Resort, Ferry Hull |
| 3 | Cavern Depths | Claustrophobic, tight | Tunnels, dead ends, air pockets, cave creatures | Flooded Mine, Crystal Caves, Bone Tunnels |
| 4 | Midnight Abyss | Dark, tense, horror | Giant shadows, mimic loot, pressure strain, thermal vents | Trench Wall, Vent Fields, Black Reef |
| 5 | The Lost City | Awe and danger | Ancient traps, guardians, shifting ruins | Drowned Plaza, Sunken Temple, Core Vault |

Each zone has these ingredients:

- A main route with a clear sense of descent, side routes with better loot, and risky shortcuts.
- Small passages that lead to air-filled caves where there is no water up to the ceiling (see 5.3).
- A safe room at the end of the zone.
- Zone-specific creatures, loot tables and ambience.

Zone transition [Built in v0.7]: the way down to the next zone (a shaft under a grate in the final basin) is hidden by a cloud of silt until the team powers the safe-room hatch. Then a sonar beacon fires, the silt settles and a title card shows the next zone's name; the host can descend, and the team keeps its bags (power cells stay behind). Every zone opens with its own title card.

Loot containers [Built in v0.7]: four tiers of crates, from common to rare: wooden crate, rusty steel locker, diver's case (good kit), captain's strongbox (valuables only). Each opens with a short animation before the contents float out.

Day cycle [Decided]: in the first zone, the time of day still matters (daylight, brightness and temperature at the surface change over the course of the level). From Zone 2 and deeper the day cycle has no effect.

Generation approach [Proposed]: each map is built from handcrafted modules (rooms, tunnels, wrecks, set pieces) that are assembled with a seed. Key set pieces and the safe rooms are always handcrafted. Loot, creatures and secondary routes are randomized. A seed can be shared so a team can replay the same layout.

## 5. Survival Systems

All numbers below are [Proposed] starting values that should be tuned during playtests.

### 5.1 Oxygen

Every diver carries an oxygen tank that drains over time and faster during heavy effort (sprinting, boosting, carrying). Tanks can be refilled in safe rooms, with consumable canisters, at air pockets, and (proposed) at oxygen stations in a few maps. When oxygen runs out, the diver starts to take damage and eventually drowns (becomes a spectator unless revived).

### 5.2 Stamina and movement

Swimming speed uses stamina. Stamina recovers while hovering. Heavy items and wounds reduce stamina and speed.

### 5.3 Air pockets and the mask [Decided]

Some small passages lead to caves with air above the water line. When a diver surfaces into such a place, the game automatically takes off the mask and puts it back when going under again. Players can breathe, talk normally and recover there. The air pockets also work as small micro-safe spots.

### 5.4 Cold [Decided]

The deeper, the colder. Cold slows stamina recovery and, in the worst case, drains health. Heating gear can be looted (heated suits, warming packs, heat flares), and warm spots (thermal vents, safe rooms) help.

### 5.5 Pressure / decompression strain [Decided, light version]

The pressure strain mechanic should not be dominant, because in reality plenty of people would die on deep dives, and the game must stay fun, not realistic. [Proposed]: a single "strain" meter that slowly fills in deep zones and when ascending too fast, adding mild effects (screen blur, shaky movement, some extra oxygen drain). It can be reduced by resting in safe rooms or air pockets. It never causes instant death on its own.

### 5.6 Safe rooms [Decided]

After each zone there is a calm area, similar to PEAK's camp areas. Nobody has to deal with oxygen there, everyone can refill, rest, swap items, and the team can regroup. [Proposed]: a safe room also contains the checkpoint spot, a storage shelf for shared items and a few friendly mini-interactions.

### 5.7 Light and visibility

The deeper, the darker. In the deeper zones the divers move only by flashlight [Decided]. Light has a battery; flares, glow sticks and lamps are available as alternatives. Darkness is a gameplay element, not just an effect.

### 5.8 Health and injuries [Proposed]

Health drops from creature attacks, hazards and impacts. Bandages and medkits heal. Some injuries (e.g., torn suit) leak oxygen until repaired with a patch kit.

## 6. Items, Gear and Loot

[Decided] All kinds of tools and survival items are allowed; the list below is a starting selection [Proposed].

- Oxygen: oxygen canisters, spare tanks, oxygen mask (upgradable).
- Light: flashlight, flares, glow sticks, headlamp.
- Movement: rope, grappling anchor, fins upgrade, handheld thruster.
- Defense: harpoon gun, noise maker, repellent, shield or cage.
- Heat: heated vest, warming packs, heat flares.
- Utility: patch kit, medkit, scanner/sonar pinger, clipboard markers, buoy markers.
- Team items: tow line, shared oxygen hose, revive kit.
- Checkpoint item [Decided]: see section 3.
- Chaos items [Proposed]: silly items in the PEAK spirit (inflatable duck, bubble gum, banana peel, sticky goo) that cause fun accidents.

Loot rules [Decided]: both random loot found in the level and a pre-dive loadout chosen in the lobby. [Decided, v0.6] Level loot sits in containers (sunken wooden crates, rusty steel lockers) that leak a visible trickle of air, so finding supplies is about reaching them, not searching the floor; opening one pops its items out for the team to share. [Proposed]: the loadout is small and cheap; the real power comes from loot found in the zones. Deeper zones have better loot, and some of it is disguised (see section 8).

Gear levels and upgrades [Decided]: every upgradable piece of gear has levels 0 to 3 (for example, the oxygen mask is level 0, 1, 2 or 3). All players start at level 0. Upgrading from level 0 to 1 can be done with XP; levels beyond 1 are bought with money found during dives. Prices should be set so that there is a sense of steady progression.

## 7. Vehicles

[Decided] Vehicles are rare, have limited fuel and give a short boost to movement. The types are:

- Jetpack (underwater thruster pack): one person, very short bursts of fast movement, low fuel, easy to waste.
- One-person dive sled: a faster, steady ride for crossing open water; limited fuel and handling issues in tunnels.
- Two-person mini submarine: carries two divers (one pilots, one can operate lights or a tool), protects from cold and creatures to some degree, but is bulky and heavy to move in tight passages.

[Proposed] rules:

- Vehicles spawn rarely, are often found low on fuel, and can be refueled with rare fuel cells.
- They can be damaged and then become useless.
- They are not allowed everywhere: narrow passages block big vehicles, which creates meaningful choices.
- Vehicles should be usable in solo play as well (e.g., sled and jetpack).

## 8. Creatures and Dangers

[Decided] Both environmental hazards and creatures exist.

Environmental hazards [Proposed]: strong currents, whirlpools, tight squeezes, collapsing rocks, hot vents, toxic gas pockets, thin ice or falling debris in certain maps, ancient traps in the last zone.

Creatures: the shallow zones have mostly simple, readable and funny creatures (jellyfish, crabs, pufferfish, aggressive fish schools). Deeper creatures are mysterious and frightening.

Horror elements [Decided]:

- The deeper, the darker, so there are strange sounds and light play.
- With the flashlight as the only view, there are giant creature shadows moving at the edge of the player's perspective.
- In the deeper zones, loot containers can actually be creatures disguised as loot boxes (mimics).

[Proposed] behavior rules:

- Some creatures hunt (they chase and need a response), others are only dangerous if the player stays close.
- Many of the giant shadows are harmless on purpose, to create tension without constant damage.
- Creatures react to light, noise and oxygen bubbles, so the team can decide to move quietly.
- Proximity voice chat may attract certain creatures (optional, difficulty-dependent).

## 9. Progression and Economy

[Decided] There are two currencies:

- **Money:** found and dug up (ore, treasure, relics) during dives. Used to unlock new maps and to buy other things such as extra looks and clothing, and to upgrade gear above level 1.
- **XP:** earned by progress (depth, survival, helping teammates). Used for cheaper cosmetics and for upgrading found gear up to level 1.

[Proposed] details:

- Money is shared when the team finishes a dive and is paid out per player according to what they contributed.
- Prices follow a curve so that early upgrades are quick and the last levels need many dives.
- Cosmetics (suits, masks, tanks, flippers, flashlight skins, emotes) never affect gameplay.

Adaptive difficulty [Decided]: before a dive the player picks a difficulty. In addition, the game monitors the average level of the team's equipment and makes the game slightly harder when the team is better equipped, so that strong gear does not trivialize the dive. [Proposed]: the adjustment is small, capped, and shown in the lobby so that it is not a surprise.

## 10. Difficulty Modes

[Decided] Four difficulty modes: Easy, Normal, Hard and Extreme (no extra "hardcore" mode, because it would be too brutal).

[Proposed] differences: oxygen drain rate, cold intensity, creature aggression and count, loot amounts, strain meter speed, and the price of consumables. Easy is forgiving and comedic, Extreme is for experienced teams.

## 11. Co-op and Multiplayer

[Decided] All of these are wanted:

- Carrying and rescue: pick up a teammate who is out of oxygen or hurt and bring them to safety.
- Rope and towing: pull teammates up, tie off routes.
- Oxygen sharing: share oxygen between divers through a hose or canister.
- Revival and spectating (see section 3).
- PEAK-like funny chaos: unintended pushes, sticky items, silly physics. This is intentional.
- No classes [Decided]: everybody has the same role; the difference comes only from equipment and choices.
- Proximity voice chat: optional.

[Proposed, implemented in v0.2 with direct IP] network model: one player hosts (peer-hosted), others join through a friend invite or lobby code (Steam later; for now the host's IP address). Up to six players per session. Single player is the same game without the lobby wait.

## 12. Story, Lobby and Endings

### 12.1 Background story [Decided: wanted; details Proposed]

A team of explorers is hired to follow a mysterious signal coming from the bottom of the ocean. Old records suggest an ancient civilization that disappeared under the sea. Each dive pushes the signal source a bit closer. Story is told through found logs, relics and the voice of a radio operator on the submarine. The tone stays lighthearted on the surface and becomes more serious in depth.

### 12.2 Lobby: the submarine [Decided]

The lobby is a large submarine interior, fully built and explorable. While players wait for each other, there are small time-killing activities. [Proposed] examples: a dart board or arcade cabinet, a fishing mini-game through a hatch, a tool locker with physics toys, a table game, a swim tank to test gear. The lobby also contains the shop terminal (unlocks, cosmetics), the gear upgrade bench, the difficulty selector, the loadout locker and the map table.

### 12.3 Endings [Decided]

The final goal is one epic scene in which the team discovers a lost civilization or finds something extraordinary. There are multiple endings, depending on the last zone reached and the overall progression. [Proposed] structure:

- Ending A (reaching the last zone): the full-length ending scene; its variant depends on team performance (number of survivors, relics collected, difficulty).
- Other endings: variants for different progress levels or choices made at the final vault (for example: take the treasure, seal the city, or contact the signal).
- Endings are collectible; the game records which have been seen.

## 13. Audio and Visual Direction

- Look: stylized, PEAK-like readability, bright and playful in the shallows, shifting to heavy contrast, deep blues and bioluminescence in the depths.
- Characters: original diver designs with customizable suits and masks.
- Sound: calm, lively ambience in the shallows, increasingly sparse and unsettling deeper. Silence and distant sounds do a lot of the work. A dynamic music layer that grows with depth.
- UI: minimal; oxygen, stamina, cold, strain and light are shown on the diver's gear or on a compact HUD. Readability in the dark is a priority.

## 14. Technical Requirements

These are requirements, not a roadmap.

- Windows PC, 3D. Camera [Decided, v0.6]: first person while alive; third-person orbit only for fallen divers' spirits.
- 1–6 player online co-op plus full single-player mode; host-based sessions with invites.
- Proximity voice chat (optional toggle).
- Procedural level assembly from handcrafted modules, seed-based so a layout can be reproduced.
- Persistent profile: currencies, gear levels, unlocked maps, cosmetics, seen endings, settings.
- Adaptive difficulty based on average gear level of the team.
- Physics-based movement, carrying, ropes and vehicles that stay stable in multiplayer.
- Creature AI with light/noise reactions.
- Localization-ready text system from day one (section 16).
- Engine [Decided, v0.2]: **Godot 4** (GDScript). Reasons: free and open source (no license fee or revenue share), text-based project files that Claude can write and test fully, Windows export from any OS, built-in high-level multiplayer, Steam integration through the GodotSteam extension.
- Asset pipeline that records the license of every third-party asset (`docs/ASSET_LICENSES.md`).

## 15. Legal and IP Guidelines

- Do not use the name, logos, characters, art, sounds or any copied content of PEAK or any other game. Reusing a general game idea (co-op climb or dive, stamina or oxygen, shared hazards) is fine; copying specific expression is not.
- All art, audio, music and text must be original or licensed for commercial use (for example CC0 or a clear commercial license). Keep a record of sources and licenses.
- Avoid real brand names and logos in-game.
- Name check: "DEEP" is a very common word and is likely already used by other games and products. Before launch, check Steam, trademark databases (for example EUIPO/TMview) and, if needed, a lawyer, or add a distinctive subtitle. This is a planning note, not legal advice.
- Respect licenses of middleware, engines and networking and voice services used by the game.

## 16. Localization

- Document and development language: English.
- Supported game languages [Decided]: English (base), Hungarian, German, Spanish, Italian, Russian, plus one additional Slavic language that other Slavic speakers broadly understand.
- [Proposed] the additional Slavic language: Polish (large player base, a major Steam market, readable for many Czech and Slovak speakers). Alternatives: Czech or Serbian/Croatian. Russian is already in the list.
- All text must be stored in language files, never in code. UI must have room for long German and Russian words. Fonts must support Latin and Cyrillic characters. Voice acting is not planned; subtitles and text only.

## 17. Open Decisions

1. ~~Engine choice (Unity or Godot).~~ Decided: Godot 4.
2. ~~Camera: third-person, first-person, or both.~~ Decided (v0.6): first person; third person only when spectating as a spirit.
3. How maps are selected for a run: random, host-chosen or voted.
4. Exact number of maps per zone (3–4) and which ones are available from the start.
5. Final game name (name clearance) and any subtitle.
6. The extra Slavic language (Polish proposed).
7. Exact ending conditions and the number of endings.
8. Whether chaos items and PEAK-like silly physics are tuned toward humor or toward difficulty.
9. Final price within the 5–10 EUR range and any planned DLC or paid cosmetics.

## 18. Steam Release Notes

This section is a checklist for when and if the game is released on Steam. Fees and rules should be verified again at that time.

- Steam Direct fee: Steam charges a one-time fee of 100 USD (or the equivalent) for each new app. The fee is credited back after the game reaches 1,000 USD in revenue. Valve keeps about 30% of sales. There is no way to publish for free: a free-to-play game also needs the fee, but it then has no purchase price and can sell items or cosmetics.
- Price: target 5–10 EUR; regional pricing should be reviewed in Steamworks.
- Account setup: Steamworks developer account, identity and tax information, and bank details.
- Store page: capsule art, trailer, screenshots, short and long description, tags (co-op, survival, diving, horror, funny), supported languages (section 16) and system requirements. Open the store page early to collect wishlists.
- Name and trademark check (see section 15) before the store page goes public.
- Steam features to consider: Steam networking/lobbies and invites, Steam Cloud saves, achievements (for example reaching each zone, each ending, saving a teammate), Remote Play Together, controller support and a Steam Deck check.
- Builds: upload through Steamworks (SteamPipe) with the .exe build; keep a default branch for the public version and a test branch.
- Testing: friend playtests with a limited number of keys, a demo, and Steam Next Fest participation are common ways to gather feedback and wishlists.
- Content survey and age rating: fill in the Steamworks content questionnaire (horror elements, mild violence); disclose any use of generative AI if applicable under Steam's rules at the time.
- Review and launch: the store page and the build go through a Valve review before release; plan the release date a few weeks out.
