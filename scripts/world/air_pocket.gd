class_name AirPocket
extends Node3D
## An enclosed chamber with air above its own water line (GDD 5.3).
## Also used for safe rooms (safe = true, warm = true).
## Origin is the bottom-centre of the interior, rotated with the chamber.

var half_size := Vector3(6, 0, 6)
var height := 12.0
var water_level := -10.0  # world-space Y of this chamber's water surface
var refill_rate := 6.0    # oxygen % per second while breathing air here
var warm := false
var safe := false


func contains(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) <= half_size.x and absf(l.z) <= half_size.z \
			and l.y >= -10.0 and l.y <= height
