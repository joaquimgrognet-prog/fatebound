class_name Villager
extends Walker
## Villageois qui se promène en foule autour du village.

var home := Vector3.ZERO
var _goal := Vector3.ZERO


func _ready() -> void:
	super()
	collision_layer = 2
	speed = randf_range(1.2, 2.0)
	home = get_parent().village
	_goal = home
	const DYES: Array[Color] = [Color(0.42, 0.16, 0.1), Color(0.2, 0.28, 0.16), Color(0.45, 0.32, 0.13), Color(0.16, 0.22, 0.34), Color(0.36, 0.28, 0.2)]
	var dye: Color = DYES.pick_random()
	var skin := Mats.pbr("plaster", 2.0, Color(0.78, 0.55, 0.42).darkened(randf_range(0.0, 0.5)), true, true)
	Sculpt.hooded(model, dye, DYES.pick_random().darkened(0.25), {"seed": randi() % 50})
	Sculpt.node(model, Sculpt.ball(0.125, 1.2), skin, Vector3(0, 1.62, 0.05))
	Sculpt.node(model, Sculpt.ball(0.022, 1.5), skin, Vector3(0, 1.61, 0.175))
	for side: float in [-1.0, 1.0]:
		Sculpt.arm(model, side, Vector3(side * 0.1, -0.28, 0.02), Vector3(side * 0.05, -0.42, 0.2), Mats.cloth(dye.darkened(0.1)), skin)
	model.scale = Vector3.ONE * randf_range(0.88, 1.05)


func pick_target() -> Vector3:
	if global_position.distance_to(_goal) < 1.5 or randf() < 0.03:
		var angle := randf() * TAU
		_goal = home + Vector3(cos(angle), 0, sin(angle)) * randf_range(2.0, 7.5)
	return _goal
