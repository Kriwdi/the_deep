class_name Pickup
extends Node3D
## A loot item lying in the level. Interact with E to collect.

const DEFS := {
	"oxygen": {"color": Color(0.3, 0.9, 1.0), "key": "item_oxygen"},
	"battery": {"color": Color(1.0, 0.85, 0.15), "key": "item_battery"},
	"warmth": {"color": Color(1.0, 0.42, 0.18), "key": "item_warmth"},
	"medkit": {"color": Color(0.95, 0.95, 0.95), "key": "item_medkit"},
	"pearl": {"color": Color(0.92, 0.92, 1.0), "key": "item_pearl", "money": 15},
	"relic": {"color": Color(1.0, 0.78, 0.25), "key": "item_relic", "money": 60},
}

var kind := "oxygen"
var _t := 0.0
var _visual: Node3D


func _ready() -> void:
	add_to_group("interactable")
	_t = randf() * 10.0
	_visual = Node3D.new()
	add_child(_visual)
	var c: Color = DEFS[kind].color
	# Scanned models (CC0) for the items that have one; a soft glow makes
	# loot readable in murky water.
	var models := {"oxygen": ["small_lpg_tank", 0.75, -0.24], "battery": ["signal_flashlight", 2.6, -0.2],
			"medkit": ["medical_box", 1.0, -0.05], "relic": ["treasure_chest", 0.5, -0.15]}
	var glow := OmniLight3D.new()
	glow.light_color = c
	glow.light_energy = 0.8
	glow.omni_range = 2.2
	glow.shadow_enabled = false
	add_child(glow)
	if models.has(kind):
		var m: Array = models[kind]
		var node := Assets.model(m[0])
		node.scale = Vector3.ONE * float(m[1])
		node.position.y = m[2]
		_visual.add_child(node)
		return
	match kind:
		"oxygen":
			BuildKit.mesh(_visual, BuildKit.cylinder(0.14, 0.14, 0.6), Vector3.ZERO, BuildKit.mat(c, 0.8))
			BuildKit.mesh(_visual, BuildKit.cylinder(0.06, 0.08, 0.14), Vector3(0, 0.36, 0), BuildKit.mat(Color(0.2, 0.2, 0.25)))
		"battery":
			var b := BoxMesh.new()
			b.size = Vector3(0.25, 0.4, 0.15)
			BuildKit.mesh(_visual, b, Vector3.ZERO, BuildKit.mat(c, 0.8))
		"warmth":
			var b2 := BoxMesh.new()
			b2.size = Vector3(0.4, 0.25, 0.12)
			BuildKit.mesh(_visual, b2, Vector3.ZERO, BuildKit.mat(c, 0.9))
		"medkit":
			var b3 := BoxMesh.new()
			b3.size = Vector3(0.45, 0.3, 0.2)
			BuildKit.mesh(_visual, b3, Vector3.ZERO, BuildKit.mat(c, 0.4))
			var cross := BoxMesh.new()
			cross.size = Vector3(0.24, 0.07, 0.21)
			BuildKit.mesh(_visual, cross, Vector3.ZERO, BuildKit.mat(Color(0.9, 0.1, 0.1), 0.6))
			BuildKit.mesh(_visual, cross, Vector3.ZERO, BuildKit.mat(Color(0.9, 0.1, 0.1), 0.6), Vector3(0, 0, PI / 2))
		"pearl":
			BuildKit.mesh(_visual, BuildKit.cylinder(0.3, 0.32, 0.12, 10), Vector3(0, -0.1, 0), BuildKit.mat(Color(0.75, 0.55, 0.7)))
			var s := SphereMesh.new()
			s.radius = 0.13
			s.height = 0.26
			BuildKit.mesh(_visual, s, Vector3(0, 0.05, 0), BuildKit.mat(c, 1.2))
		_:
			BuildKit.mesh(_visual, BuildKit.low_poly_sphere(0.25, 5, 3), Vector3.ZERO, BuildKit.mat(c, 1.0))
			BuildKit.mesh(_visual, BuildKit.cylinder(0.05, 0.12, 0.35, 5), Vector3(0, 0.3, 0), BuildKit.mat(c, 1.0))


func _process(delta: float) -> void:
	_t += delta
	_visual.rotation.y += delta * 0.8
	_visual.position.y = sin(_t * 2.0) * 0.08


func get_prompt() -> String:
	return Loc.t("prompt_pickup", [Loc.t(DEFS[kind].key)])


## The host decides who gets an item, so two divers cannot both take it.
func interact(_diver: Node) -> void:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive:
		dive.request_pickup(name)
