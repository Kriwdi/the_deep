class_name Biome
extends RefCounted
## Every stage of the dive can be one of two different worlds; the dive seed
## picks one (or the host does, in the Dive Planner) so runs do not repeat.
##   Stage 1  reef                      the Sunlit Shallows (calm, still deadly)
##   Stage 2  wrecks | kelp             Twilight Wrecks or the Kelp Forest
##   Stage 3  mine   | ice              Cavern Depths or the Frozen Trench
##   Stage 4  abyss  | rift             Midnight Abyss or the Ember Rift
##   Stage 5  city   | caldera          the Lost City (after the abyss) or the
##                                      Caldera Heart (after the rift)
## Stage 5 follows stage 4's branch: the two endings are two different roads.

const STAGES := {
	1: ["reef"],
	2: ["wrecks", "kelp"],
	3: ["mine", "ice"],
	4: ["abyss", "rift"],
	5: ["city", "caldera"],
}

## The colour of each world on charts and cards.
const COLORS := {
	"reef": Color(0.35, 0.85, 0.95),
	"wrecks": Color(0.35, 0.55, 0.85),
	"kelp": Color(0.45, 0.8, 0.35),
	"mine": Color(0.8, 0.6, 0.3),
	"ice": Color(0.75, 0.9, 1.0),
	"abyss": Color(0.4, 0.3, 0.8),
	"rift": Color(1.0, 0.45, 0.2),
	"city": Color(0.4, 0.95, 0.75),
	"caldera": Color(1.0, 0.75, 0.25),
}


## The world of a stage for a route ({2: id, 3: id, 4: id}); missing stages
## fall back to the first option.
static func of(stage: int, route: Dictionary) -> String:
	var opts: Array = STAGES.get(stage, ["reef"])
	if stage == 5:
		return "caldera" if str(route.get(4, route.get("4", "abyss"))) == "rift" else "city"
	var b := str(route.get(stage, route.get(str(stage), opts[0])))
	return b if b in opts else str(opts[0])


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


static func color(id: String) -> Color:
	return COLORS.get(id, Color(0.6, 0.9, 1.0))


static func title(id: String) -> String:
	return Loc.t("biome_" + id)
