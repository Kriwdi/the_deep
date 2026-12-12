# DEEP

A co-op survival-dive game (1–6 players) for Windows, made with Godot 4.
The full concept is in [docs/GDD.md](docs/GDD.md); what is already built is in [docs/STATUS.md](docs/STATUS.md).

## Play the latest build (Windows)

Every push to `main` is tested and built by GitHub Actions:

1. Open the **Actions** tab of this repository and click the latest green **Test and build Windows** run.
2. Download the **DEEP-windows** artifact (a zip) at the bottom of the page.
3. Unzip it and run `DEEP.exe`. Windows SmartScreen may warn because the file is not signed: choose *More info → Run anyway*.

## Gyors útmutató (magyar)

- **Játék kipróbálása:** a GitHubon az *Actions* fülön nyisd meg a legutóbbi zöld „Test and build Windows” futást, töltsd le alul a **DEEP-windows** csomagot, csomagold ki, és indítsd el a `DEEP.exe`-t. Ha a Windows figyelmeztet („ismeretlen kiadó”), válaszd: *További információ → Futtatás mindenképp*.
- **Irányítás:** a játékban a **H** gomb mutatja; **F1** váltja a nyelvet (magyar/angol); **Esc** a menü.
- **Szerkesztés (nem kötelező):** töltsd le a Godot 4.3-at (godotengine.org), és nyisd meg vele a `project.godot` fájlt.

## Controls

| Key | Action |
|---|---|
| WASD | swim / walk |
| Mouse | look |
| Space | swim up / jump / climb out of the water |
| C or Ctrl | swim down |
| Shift | sprint (uses stamina and more oxygen) |
| F | flashlight |
| E | interact / pick up |
| 1–4 | use oxygen canister / battery / warming pack / medkit |
| V | first / third person |
| F1 | language |
| H | show / hide controls |
| Esc | menu |

## For developers

- Engine: Godot **4.3** (standard build, GDScript). Open `project.godot`.
- Run the automated test: `godot --headless --path . res://tests/smoke_test.tscn` (exit code 0 = all checks pass).
- Render review screenshots (needs a display): `godot --path . res://tests/screenshots.tscn -- /some/output/dir`.
- Export: preset "Windows Desktop" in `export_presets.cfg`; CI does this in `.github/workflows/build.yml`.

### Layout

```
scenes/main.tscn          entry scene (one dive)
scripts/main.gd           builds zone, diver, atmosphere, HUD
scripts/core/             autoloads: GameState (seed, difficulty, settings), Loc (languages), GameInput (key bindings)
scripts/player/diver.gd   movement, camera, flashlight, survival stats, items
scripts/world/            zone generator, air pockets, hazards, creatures, pickups, sky/underwater look
scripts/ui/               HUD and menus
locale/*.json             every player-facing string, one file per language
tests/                    smoke test and screenshot scenes
docs/                     GDD, status, asset licenses
```
