# Notes for Claude

- Project owner communicates in **Hungarian**; code, comments, docs and commit messages are in **English** (GDD 16).
- `docs/GDD.md` is the design source of truth; keep `docs/STATUS.md` in sync with what is built.
- Engine: Godot 4.3, GDScript, Forward+ renderer. Everything is built from code (no editor-authored scenes besides `scenes/main.tscn`), so changes stay reviewable as text.
- Never hard-code player-facing text: add a key to **every** file in `locale/` and use `Loc.t("key", [args])`.
- New input actions go in `scripts/core/game_input.gd` (physical keys).
- Divers are found through the `"divers"` group and interactables through `"interactable"` (needs `get_prompt()` and `interact(diver)`), so features work for 1–6 players.
- Multiplayer: each diver is owned by its peer (`is_local`); only the owner simulates stats and applies damage. Anything shared (items, zone completion, restarts) goes through host RPCs in `scripts/dive.gd` / `scripts/main.gd`, which live at the same node path on every peer. Run the two-process net test after touching networking.
- Opaque materials: `BuildKit.mat()` (world shader with detail/caustics) or `BuildKit.smooth()` for gear; additive effects need `fog_disabled`.
- Detailed props and creatures are procedural meshes built with `MeshLib` (loft, tube, sphere, fin, box) and painted with vertex colours; cache them with `MeshLib.cached(key, builder)` and render with `SeaLife.reef_mat()` / `SeaLife.creature_mat()` (or `DiverParts.material()` for divers). Double-sided fins and boxes go in a separate, non-indexed SurfaceTool so smoothing does not ruin their normals.
- Level content must be reproducible from the dive seed: use the zone's `_rng`, never `randf()`, for anything that affects layout or loot.
- Record every third-party asset in `docs/ASSET_LICENSES.md`; do not copy anything from PEAK or other games.
- Before committing: run `godot --headless --path . res://tests/smoke_test.tscn` (must exit 0) and the net test (see README). In the cloud container, Godot is not preinstalled: download `Godot_v4.3-stable_linux.x86_64.zip` from the godotengine GitHub releases. Headless runs print harmless `Parameter "m" is null` renderer errors.
- Screenshots for visual review: `xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 res://tests/screenshots.tscn -- <dir>` (needs `mesa-vulkan-drivers`).
