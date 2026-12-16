# DEEP

A co-op survival-dive game (1–6 players) for Windows, made with Godot 4.
The full concept is in [docs/GDD.md](docs/GDD.md); what is already built is in [docs/STATUS.md](docs/STATUS.md).

## Play the latest build (Windows)

Every push to `main` is tested and built by GitHub Actions:

1. Open the **Actions** tab of this repository and click the latest green **Test and build Windows** run.
2. Download the **DEEP-setup** artifact at the bottom of the page and run `DEEP_Setup_<version>.exe` (installs per user into `%LOCALAPPDATA%\Programs\DEEP`, no admin rights, Start menu and desktop shortcuts, uninstaller). Windows SmartScreen may warn because the file is not signed: choose *More info → Run anyway*.
3. Later versions: if you already have DEEP installed, the small **DEEP-update** artifact (`DEEP_Update_<version>.exe`, about 2 MB) is enough. It only replaces the game pack; the textures and models (`DEEP_assets.pck`) stay. When the update notes say "new assets", run the full setup again.

## Gyors útmutató (magyar)

- **Játék kipróbálása:** a GitHubon az *Actions* fülön nyisd meg a legutóbbi zöld „Test and build Windows” futást, töltsd le alul a **DEEP-setup** csomagot, és futtasd a `DEEP_Setup_<verzió>.exe` telepítőt (nem kell rendszergazda, Start menü és asztali ikon is lesz). Ha már telepítve van, elég a kicsi **DEEP-update** (kb. 2 MB): ez csak a játékfájlt cseréli, a textúrák maradnak. Ha a Windows figyelmeztet („ismeretlen kiadó”), válaszd: *További információ → Futtatás mindenképp*.
- **Irányítás:** a játékban a **H** gomb mutatja; **F1** váltja a nyelvet (magyar/angol); **Esc** a menü. A táska 5 helyes: **1–5** előveszi (kézbe) az adott helyen lévő tárgyat, **E** használja, görgővel választasz, **G**-vel eldobod. **Q**-val megjelölöd, amire nézel (a csapat látja); a víz alatti robogót kézben tartva lenyomott **E**-vel vezeted. A **Beállítások** menüben állítható a látószög, az egérérzékenység, a fordított egér, a fejmozgás, a teljes képernyő és a V-Sync. Ha valamire nézel, csak a neve jelenik meg, közelről pedig körvonalat kap.
- **Cél:** a mély cenote biztonsági kamrájában lévő zsiliphez 3 energiacella kell. Ezeket minden merülésnél máshol rejti el a pálya (mellékbarlangok, roncs, romok, légbuborék…). A kincs csak akkor számít, ha beviszed egy biztonsági kamrába.
- **Zónák:** ha a csapat bekapcsolta a zsilipet, a host a *Lemerülés* gombbal továbbviszi mindenkit a következő zónába (a táska tartalma megmarad). A főmenüben a kezdő zóna is választható.
- **Világok:** a 2–4. szakasznak két-két világa van, a merülés magja dönt, melyik jön (a Merülés-tervezőben a host rögzítheti): Alkonyati roncsok vagy Hínárerdő (hullámzás, tűzanemónák, robbanó gázhólyagok), Barlangmélyek vagy Fagyott árok (fagypont alatti víz, brinikulák, lezuhanó jégcsapok, meleg források), Éjféli mélység, Parázshasadék (lávarepedések, gejzírek, lávabombát szóró vulkánok) vagy A holtak tava (sóstó, lidércfények, amelyeket a lámpa távol tart, fogva tartó fekete iszap, vízbe fúlt erdő). Az 5. a 4.-et követi: a mélység után Az elveszett város, a hasadék után A kráter szíve, ahol a vulkán belsejében felfelé kell feljutni, a tó után Az elsüllyedt templom, csapdákkal teli akadálypálya (lengő pengék, zúzókövek, nyílfalak, forró rácsok, forgó rudak).
- **Ládák:** faláda, rozsdás láda, sárga búvártáska (jobb felszerelés) és kincsesláda (csak értékek). E-vel nyitod, a tartalom a fedél felnyílása után emelkedik ki.
- **Ha beragadnál:** a játék magától kiszabadít, de az Esc menüben is van „Beragadtam” gomb.
- **Lobby:** az egyéni játék és a hostolás is egy zárt, beltéri merülőbázison indul. Van benne edzőmedence 20 méteres mélykúttal, ugrótorony (a csobbanásmérő méri a magasságot), karikapálya stopperrel, kagylók a medence és a kút alján, harang, felszerelésfal, akvárium, rekordtábla, az utolsó merülés mélységgrafikonja egy nagy kijelzőn és a befejezések vitrinje. A host a medence melletti *Merülés-tervezőnél* (E) állítja be a nehézséget és a kezdő zónát, és ott indítja a merülést mindenkinek. Ha a csapat odaveszett, a statisztika grafikonon mutatja, ki mikor milyen mélyen járt.
- **Közös játék:** az egyik játékos a főmenüben a *Közös merülés hostolása* gombot nyomja meg, a többiek beírják az ő IP-címét, és a *Csatlakozás* gombra kattintanak. Azonos hálózaton (pl. otthon) a host helyi IP-címe kell (Windows: `ipconfig` → IPv4-cím, pl. 192.168.1.23). Interneten keresztül a hostnak a routerén továbbítania kell az UDP 24680-as portot, vagy mindenki egy virtuális LAN programot használ. A Windows tűzfal az első hostolásnál engedélyt kér: engedélyezd.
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
| E | interact / pick up the thing you look at (it shows its name and, up close, an outline); otherwise use the item in your hand; on a teammate: share oxygen; at a recall pod: call fallen teammates back |
| 1–5 | take the item in that bag slot in hand (press again to put it away); E then uses it with an animation (oxygen canister, battery, warming pack, medkit, flare) |
| Mouse wheel / G | select a bag slot / drop the selected item |
| E held, scooter in hand | ride the dive scooter where you look (runs on the flashlight battery) |
| Q | mark the spot you look at for the whole team |
| T | tow the teammate you look at on a line (T again: let go) |
| Gamepad | left stick swim, right stick look, A/B up/down, X or RT use, Y torch, LB/RB item, d-pad up mark, left tow, Start menu |
| M | sonar map (shows only where the team has been) |
| F1 | language |
| Left click | when down: switch the teammate you watch |
| H | show / hide controls |
| Esc | menu |

## For developers

- Engine: Godot **4.3** (standard build, GDScript). Open `project.godot`.
- Run the automated test: `godot --headless --path . res://tests/smoke_test.tscn` (exit code 0 = all checks pass).
- Prop test (a diver walks into every piece of furniture in the lobby and the safe room and back out): `godot --headless --path . res://tests/prop_test.tscn`
- Stuck test (a bot swims every route and tunnel): `godot --headless --path . res://tests/stuck_test.tscn -- <seed> [z2|z3|z4|z5] [w=<world>]` (`z2` = Zone 2 … `z5` = Zone 5; `w=kelp|ice|rift|caldera|lake|temple` = one of that stage's other worlds).
- Hole test (no way out of the level into the void): `godot --headless --path . res://tests/hole_test.tscn -- <seed> [z2|z3|z4|z5] [w=<world>]`.
- Top-down map of a seed: `godot --headless --path . --script res://tools/map_preview.gd -- <seed> map.png [zone] [world]`.
- Network test: start `godot --headless --path . res://tests/net_test.tscn -- host` and then `... -- client` in a second terminal.
- Regenerate sounds: `python3 tools/gen_audio.py` (needs numpy).
- Render review screenshots (needs a display): `godot --path . res://tests/screenshots.tscn -- /some/output/dir`.
- Export: `tools/build_installer.sh <godot>` exports preset "Windows Desktop" (`DEEP.exe` + the small game pack `DEEP.pck`) and preset "Windows Assets" (`DEEP_assets.pck`: everything under `assets/ph`, mounted at start-up by `GameState._init`), then builds `build/DEEP_Setup_<ver>.exe` and `build/DEEP_Update_<ver>.exe` with NSIS (`installer/deep.nsi`). CI does the same in `.github/workflows/build.yml`. Roughness/AO (ARM) textures are imported at 512 px to keep the download small.

### Layout

```
scenes/main.tscn          entry scene
scripts/main.gd           app: main menu <-> dive, host starts/restarts dives for everyone
scripts/dive.gd           one dive: zone, divers, host rules (items, exit, team wipe), spectating
scripts/core/             autoloads: GameState (settings, profile), Loc (languages), GameInput (keys), Net (solo/host/join), Sfx (sound)
scripts/player/           diver (movement, stats, network sync, co-op), diver_rig (3rd-person body), fp_arms (1st-person arms)
shaders/                  world surfaces, sea surface, sun shafts, marine snow
assets/audio/             generated sounds (tools/gen_audio.py)
scripts/world/            zone generator, air pockets, hazards, creatures, pickups, sky/underwater look
scripts/ui/               HUD, main menu, UI theme
locale/*.json             every player-facing string, one file per language
tests/                    smoke test and screenshot scenes
docs/                     GDD, status, asset licenses
```
