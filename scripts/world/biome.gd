class_name Biome
extends RefCounted
## Every stage of the dive can be one of two different worlds; the dive seed
## picks one (or the host does, in the Dive Planner) so runs do not repeat.
##   Stage 1  reef                      the Sunlit Shallows (calm, still deadly)
##   Stage 2  wrecks | kelp             Twilight Wrecks or the Kelp Forest
##   Stage 3  mine   | ice | lumen      Cavern Depths, the Frozen Trench or
##                                      the Lantern Gardens
##   Stage 4  abyss  | rift | lake      Midnight Abyss, the Ember Rift or the
##                                      Lake of the Dead
##   Stage 5  city   | caldera | temple the Lost City (after the abyss), the
##                                      Caldera Heart (after the rift) or the
##                                      Drowned Temple (after the lake)
## Stage 5 follows stage 4's branch: the three endings are different roads.

const STAGES := {
	1: ["reef"],
	2: ["wrecks", "kelp"],
	3: ["mine", "ice", "lumen"],
	4: ["abyss", "rift", "lake"],
	5: ["city", "caldera", "temple"],
}

## The first world of every stage (the tests' default route).
const CLASSIC := {2: "wrecks", 3: "mine", 4: "abyss"}

## The colour of each world on charts and cards.
const COLORS := {
	"reef": Color(0.35, 0.85, 0.95),
	"wrecks": Color(0.35, 0.55, 0.85),
	"kelp": Color(0.45, 0.8, 0.35),
	"mine": Color(0.8, 0.6, 0.3),
	"ice": Color(0.75, 0.9, 1.0),
	"lumen": Color(0.5, 0.95, 0.8),
	"abyss": Color(0.4, 0.3, 0.8),
	"rift": Color(1.0, 0.45, 0.2),
	"city": Color(0.4, 0.95, 0.75),
	"caldera": Color(1.0, 0.75, 0.25),
	"lake": Color(0.6, 0.8, 0.7),
	"temple": Color(0.95, 0.82, 0.5),
}

## Stage 5 after each stage-4 world.
const FINALE := {"abyss": "city", "rift": "caldera", "lake": "temple"}


## The world of a stage for a route ({2: id, 3: id, 4: id}); missing stages
## fall back to the first option.
static func of(stage: int, route: Dictionary) -> String:
	var opts: Array = STAGES.get(stage, ["reef"])
	if stage == 5:
		return str(FINALE.get(str(route.get(4, route.get("4", "abyss"))), "city"))
	var b := str(route.get(stage, route.get(str(stage), opts[0])))
	return b if b in opts else str(opts[0])


## The stage-4 world that leads to a stage-5 world.
static func lead_in(final_id: String) -> String:
	for k in FINALE:
		if FINALE[k] == final_id:
			return k
	return "abyss"


## A route rolled from the seed, with the host's fixed picks ("auto" = roll).
static func roll(seed_value: int, picks: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_value * 2654435761 + 17)
	var out := {}
	for s in [2, 3, 4]:
		var opts: Array = STAGES[s]
		var p := str(picks.get(s, picks.get(str(s), "auto")))
		out[s] = p if p in opts else opts[rng.randi() % opts.size()]
	return out


## The first worlds keep their old per-stage locale keys.
const OLD := {"reef": 1, "wrecks": 2, "mine": 3, "abyss": 4, "city": 5}


static func depths(id: String) -> String:
	return Loc.t("zone_depths_%d" % OLD[id]) if OLD.has(id) else Loc.t("biome_depths_" + id)


static func goal(id: String) -> String:
	if id == "reef":
		return Loc.t("goal")
	return Loc.t("goal_%d" % OLD[id]) if OLD.has(id) else Loc.t("goal_" + id)


static func supply_msg(id: String) -> String:
	return Loc.t("msg_supply_%d" % OLD[id]) if OLD.has(id) else Loc.t("msg_supply_" + id)


## What waits below the hatch (shown when a zone is completed).
static func next_text(id: String) -> String:
	return Loc.t("complete_next_%d" % (OLD[id] - 1)) if OLD.has(id) else Loc.t("next_" + id)


## Prefix of the zone's sign text keys.
static func sign_prefix(id: String) -> String:
	if id == "reef":
		return "sign_"
	return "sign%d_" % OLD[id] if OLD.has(id) else "sign_%s_" % id


static func stage_of(id: String) -> int:
	for st in STAGES:
		if id in STAGES[st]:
			return st
	return 1


static func color(id: String) -> Color:
	return COLORS.get(id, Color(0.6, 0.9, 1.0))


static func title(id: String) -> String:
	return Loc.t("biome_" + id)


## Name of a stage for menus, following the host's picks: the picked world,
## or both worlds when the seed decides ("Twilight Wrecks / Kelp Forest").
static func stage_label(stage: int) -> String:
	var pick := GameState.route_pick(4 if stage == 5 else stage)
	var opts: Array = STAGES.get(stage, ["reef"])
	if opts.size() == 1:
		return title(opts[0])
	if pick != "auto":
		return title(of(stage, {4: pick}) if stage == 5 else pick)
	if opts.size() > 2:
		return Loc.t("route_auto")
	var names: Array[String] = []
	for o in opts:
		names.append(title(o))
	return " / ".join(names)
