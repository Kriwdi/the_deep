class_name Logbook
extends RefCounted
## The diver's logbook: every kind of creature (and the vents) gets written
## in the first time it is seen close enough. Kept in the profile; the Dive
## Station's board shows what has been found. Creatures join the group
## "creature" with a "log" meta naming their entry.

## Entry -> how close (m) it must be to count as seen.
const ENTRIES := {
	"reef_fish": 10.0, "sardine": 10.0, "parrot": 10.0, "grouper": 10.0, "turtle": 14.0, "manta": 18.0,
	"crab": 5.0, "urchin": 4.0, "air_station": 6.0, "jelly": 8.0, "moray": 6.0, "cave_fish": 8.0, "vent": 14.0,
	"lure": 9.0, "leviathan": 90.0, "sentinel": 25.0,
	"stinger": 6.0, "gas_pod": 7.0, "habitat": 25.0, "brinicle": 14.0, "icicle": 12.0, "drill_camp": 25.0, "warm_seep": 10.0,
	"flash_anemone": 8.0, "glowfall": 14.0, "lantern_grove": 30.0,
	"lava_crack": 8.0, "geyser": 12.0, "ember_cone": 30.0, "lander": 20.0, "fixed_line": 10.0, "rockfall": 10.0,
	"brine_lake": 30.0, "wisp": 10.0, "sink_mud": 8.0, "whale_fall": 25.0, "stone_circle": 20.0, "drowned_forest": 18.0,
	"pendulum": 12.0, "crusher": 12.0, "dart_wall": 12.0, "scald_grate": 8.0, "spinner": 14.0, "temple_gate": 25.0, "trap_lever": 6.0, "arrival_buoy": 8.0, "octopus": 6.0, "reef_shark": 20.0, "vampire_squid": 7.0, "siphonophore": 9.0,
	"gull": 40.0, "dolphin": 30.0,
}


static func found() -> PackedStringArray:
	return str(GameState.profile.get("logbook", "")).split(",", false)


## Records the entry; true if it is new.
static func record(entry: String) -> bool:
	if not ENTRIES.has(entry):
		return false
	var f := found()
	if entry in f:
		return false
	f.append(entry)
	GameState.profile["logbook"] = ",".join(f)
	GameState.save_profile()
	return true


## Story slates read (ids from `StoryNote.IDS`).
static func notes_found() -> PackedStringArray:
	return str(GameState.profile.get("notes", "")).split(",", false)


static func record_note(id: String) -> bool:
	var f := notes_found()
	if id in f:
		return false
	f.append(id)
	GameState.profile["notes"] = ",".join(f)
	GameState.save_profile()
	return true


static func tag(node: Node, entry: String) -> void:
	node.add_to_group("creature")
	node.set_meta("log", entry)


## Looks round the diver for creatures not yet in the logbook; returns the
## entries written in now.
static func scan(d: Diver) -> Array[String]:
	var out: Array[String] = []
	if d == null or d.dead or d.camera == null:
		return out
	var f := found()
	var eye := d.camera.global_position
	var fwd := -d.camera.global_transform.basis.z
	for n in d.get_tree().get_nodes_in_group("creature"):
		var e := str((n as Node).get_meta("log", ""))
		if e == "" or e in f or e in out:
			continue
		var p: Vector3 = (n as Node3D).global_position
		var to := p - eye
		var dist := to.length()
		if dist > float(ENTRIES.get(e, 8.0)) or (dist > 2.0 and fwd.dot(to / dist) < 0.5):
			continue
		if record(e):
			out.append(e)
	return out
