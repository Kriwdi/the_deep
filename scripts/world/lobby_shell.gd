class_name LobbyShell
extends Node3D
## A conch hidden on the lagoon floor of the lobby (each player finds their
## own set). Glints now and then so a sharp eye can spot it.

var _glint: OmniLight3D
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	var m := Assets.model("lambis_shell")
	m.scale = Vector3.ONE * 1.6
	add_child(m)
	_glint = OmniLight3D.new()
	_glint.light_color = Color(1.0, 0.85, 0.7)
	_glint.omni_range = 2.0
	_glint.position = Vector3(0, 0.3, 0)
	_glint.shadow_enabled = false
	add_child(_glint)
	_t = randf() * 4.0


func _process(delta: float) -> void:
	_t += delta
	_glint.light_energy = 0.4 + 1.4 * pow(maxf(0.0, sin(_t * 1.3)), 12.0)


func get_prompt() -> String:
	return Loc.t("prompt_shell")


func interact(_diver: Node) -> void:
	(get_parent() as Lobby).collect_shell(self)
