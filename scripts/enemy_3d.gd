class_name Enemy3D
extends Walker
## Ombre : patrouille, puis poursuit le joueur dès qu'il approche.

signal died

const SIGHT := 17.0

var hp := 60
var target: Node3D
var home := Vector3.ZERO
var hunting := false

var _materials: Array
var _attack := 0.0
var _wander := Vector3.ZERO


func _ready() -> void:
	super()
	add_to_group("enemy")
	collision_layer = 2
	collision_mask = 1 | 2
	speed = randf_range(2.8, 3.8)
	home = global_position
	_wander = home
	_materials = Sculpt.hooded(model, Color(0.075, 0.06, 0.1), Color(0.1, 0.07, 0.13), {"wraith": true, "seed": randi() % 50}).materials
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("rim", Color(0.45, 0.12, 0.75, 0.35))
	model.scale = Vector3.ONE * randf_range(1.05, 1.3)
	var void_material := StandardMaterial3D.new()
	void_material.albedo_color = Color(0.005, 0.0, 0.01)
	Sculpt.node(model, Sculpt.ball(0.15, 1.15), void_material, Vector3(0, 1.62, 0.03))
	for x: float in [-0.055, 0.055]:
		part(model, Sculpt.ball(0.021, 0.6), Vector3(x, 1.64, 0.18), Color(1, 0.22, 0.06), 9.0)
	var bone := Mats.pbr("plaster", 3.0, Color(0.42, 0.36, 0.38), true, true)
	for side: float in [-1.0, 1.0]:
		var arm := Sculpt.arm(model, side, Vector3(side * 0.17, -0.2, 0.14), Vector3(side * 0.1, -0.18, 0.5), _materials[0], bone)
		for i in 4:
			var root := Vector3(side * 0.1 + (i - 1.5) * 0.028, -0.18, 0.52)
			Sculpt.node(arm, Sculpt.tube_mesh(PackedVector3Array([root, root + Vector3(0, 0.03, 0.09), root + Vector3(0, -0.05, 0.19)]),
				PackedFloat32Array([0.012, 0.01, 0.002]), 6), bone)
	var smoke := Vfx.trail(Color(0.12, 0.05, 0.2), false)
	smoke.amount = 14
	smoke.lifetime = 1.3
	smoke.position.y = 0.25
	model.add_child(smoke)


func pick_target() -> Vector3:
	if is_instance_valid(target) and (hunting or global_position.distance_to(target.global_position) < SIGHT):
		return target.global_position
	if global_position.distance_to(_wander) < 1.5 or randf() < 0.05:
		_wander = home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	return _wander


func _physics_process(delta: float) -> void:
	super(delta)
	_attack -= delta
	if _attack <= 0.0 and is_instance_valid(target) and global_position.distance_to(target.global_position) < 1.5:
		_attack = 1.0
		Game.hurt_player(10)
	if global_position.y < -6.0:
		global_position = home + Vector3.UP


func take_hit(spell_id: String, damage: int, from: Vector3) -> void:
	if hp <= 0:
		return
	hp -= damage
	hunting = true
	var away := global_position - from
	away.y = 0.0
	push(away.normalized() * 5.0)
	if spell_id == "ice":
		slow_time = 4.0
		for material: ShaderMaterial in _materials:
			material.set_shader_parameter("frost", 1.0)
		Game.mark("ice")
	if hp <= 0:
		Vfx.burst(get_parent(), global_position + Vector3.UP * 0.7, "bolt", 0.8)
		Game.enemy_killed()
		died.emit()
		queue_free()
