class_name ChemLight
extends Node3D
## A cracked light stick lying where a diver dropped it: it sinks to the
## floor, then glows softly in its diver's colour for the rest of the zone,
## marking the way back through caves and wrecks. Cosmetic: every peer
## places its own (no collision).

const SINK := 1.4  # m/s

var tint := Color(0.55, 1.0, 0.3)
var _rest_y := 0.0
var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	add_to_group("chemlight")
	var glow := Pickup.pbr(tint, 0.2, 0.0, 5.0)
	var stick := BuildKit.mesh(self, BuildKit.cylinder(0.016, 0.016, 0.2, 10), Vector3(0, 0.02, 0), glow, Vector3(0, 0.4, PI * 0.5))
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	BuildKit.mesh(self, BuildKit.cylinder(0.019, 0.019, 0.03, 10), Vector3(0, 0.02, 0) + Basis.from_euler(Vector3(0, 0.4, PI * 0.5)) * Vector3(0, 0.11, 0),
			Pickup.pbr(Color(0.08, 0.08, 0.09), 0.5), Vector3(0, 0.4, PI * 0.5))
	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.light_energy = 1.3
	_light.omni_range = 7.0
	_light.omni_attenuation = 1.4
	_light.light_volumetric_fog_energy = 1.5
	_light.position = Vector3(0, 0.25, 0)
	add_child(_light)


## Finds the floor under the drop point (a ray, so wreck decks and cave
## floors count) and sinks towards it.
func settle() -> void:
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0)
	var skip: Array[RID] = []
	for d in get_tree().get_nodes_in_group("divers"):
		skip.append((d as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_rest_y = (hit.position.y + 0.02) if hit else from.y - 0.5


func _process(delta: float) -> void:
	_t += delta
	if global_position.y > _rest_y:
		global_position.y = maxf(_rest_y, global_position.y - SINK * delta)
		rotation.y += delta * 1.5
	_light.light_energy = 1.2 + 0.1 * sin(_t * 1.7)
