class_name Player3D
extends CharacterBody3D
## Mage à la troisième personne : déplacement, saut, caméra et sorts.

const SPEED := 7.0
const JUMP := 7.5
const RANGE := 32.0

var spawn := Vector3.ZERO
var camera := Camera3D.new()
var yaw := 0.0
var pitch := -0.3

var _pivot := Node3D.new()
var _model := Node3D.new()
var _orb: MeshInstance3D
var _orb_light: OmniLight3D
var _cooldown := 0.0
var _bob := 0.0


func _ready() -> void:
	collision_mask = 1 | 2
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	collision.shape = capsule
	collision.position.y = 0.85
	add_child(collision)
	_build_model()

	_pivot.top_level = true
	add_child(_pivot)
	var arm := SpringArm3D.new()
	arm.spring_length = 5.2
	arm.margin = 0.3
	arm.add_excluded_object(get_rid())
	_pivot.add_child(arm)
	arm.add_child(camera)
	camera.fov = 60
	camera.current = true
	Game.changed.connect(_update_orb)
	_update_orb()
	_move_camera()


func _build_model() -> void:
	add_child(_model)
	_model.rotation.y = PI
	Sculpt.hooded(_model, Color(0.1, 0.14, 0.3), Color(0.055, 0.075, 0.17), {"seed": 3})
	var skin := Mats.pbr("plaster", 2.0, Color(0.95, 0.76, 0.66), true, true)
	var white := Mats.cloth(Color(0.78, 0.78, 0.82))
	Sculpt.node(_model, Sculpt.ball(0.115, 1.25), skin, Vector3(0, 1.6, 0.015))
	Sculpt.node(_model, Sculpt.tube_mesh(PackedVector3Array([Vector3(0, 1.655, 0.115), Vector3(0, 1.62, 0.145), Vector3(0, 1.59, 0.155), Vector3(0, 1.578, 0.12)]),
		PackedFloat32Array([0.012, 0.017, 0.021, 0.012]), 10), skin)
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.03, 0.04, 0.06)
	eye.roughness = 0.05
	for side: float in [-1.0, 1.0]:
		Sculpt.node(_model, Sculpt.ball(0.013), eye, Vector3(side * 0.042, 1.632, 0.118))
		Sculpt.node(_model, Sculpt.tube_mesh(PackedVector3Array([Vector3(side * 0.018, 1.652, 0.128), Vector3(side * 0.045, 1.664, 0.124), Vector3(side * 0.078, 1.65, 0.098)]),
			PackedFloat32Array([0.009, 0.012, 0.005]), 8, 0.1), white)
		Sculpt.node(_model, Sculpt.tube_mesh(PackedVector3Array([Vector3(side * 0.004, 1.568, 0.145), Vector3(side * 0.045, 1.555, 0.14), Vector3(side * 0.075, 1.51, 0.115)]),
			PackedFloat32Array([0.013, 0.014, 0.003]), 8, 0.1), white)
	# Barbe argentée.
	var beard: Array[Vector2] = [Vector2(1.22, 0.008), Vector2(1.34, 0.055), Vector2(1.48, 0.1), Vector2(1.58, 0.105)]
	Sculpt.node(_model, Sculpt.lathe(beard, 30, 0.35, 13, 0.02, 2.9, 7), Mats.cloth(Color(0.72, 0.72, 0.76)), Vector3(0, 0, 0.1), Vector3(0, PI, 0))
	Sculpt.node(_model, Sculpt.lathe(beard, 30, 0.35, 13, 0.02, 2.9, 7), Mats.cloth(Color(0.72, 0.72, 0.76)), Vector3(0, 0, 0.1))
	var sleeve := Mats.cloth(Color(0.1, 0.14, 0.3))
	Sculpt.arm(_model, 1.0, Vector3(0.12, -0.27, 0.0), Vector3(0.08, -0.45, 0.19), sleeve, skin)
	Sculpt.arm(_model, -1.0, Vector3(-0.15, -0.22, 0.08), Vector3(-0.2, -0.2, 0.36), sleeve, skin)
	# Bâton noueux et cristal enserré.
	var staff := Node3D.new()
	staff.position = Vector3(-0.4, 0.0, 0.4)
	_model.add_child(staff)
	var bark := Mats.pbr("bark", 1.6, Color(1.5, 1.2, 1.0), true, true)
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 13:
		var k := i / 12.0
		points.append(Vector3(sin(k * 9.0) * 0.018, 0.03 + k * 1.72, cos(k * 7.0) * 0.016))
		radii.append(0.02 + 0.012 * k + 0.005 * sin(k * 23.0))
	Sculpt.node(staff, Sculpt.tube_mesh(points, radii, 10, 0.08), bark)
	for i in 4:
		var a := TAU * i / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		Sculpt.node(staff, Sculpt.tube_mesh(PackedVector3Array([Vector3(0, 1.72, 0), out * 0.1 + Vector3.UP * 1.82, out * 0.105 + Vector3.UP * 1.95, out * 0.03 + Vector3.UP * 2.08]),
			PackedFloat32Array([0.022, 0.017, 0.012, 0.004]), 7), bark)
	_orb = Sculpt.node(staff, Sculpt.crystal(0.055, 0.24), null, Vector3(0, 1.93, 0))
	_orb_light = OmniLight3D.new()
	_orb_light.omni_range = 5.0
	_orb_light.light_energy = 0.35
	_orb_light.position = Vector3(0, 1.95, 0)
	staff.add_child(_orb_light)


func _update_orb() -> void:
	var color: Color = Game.SPELLS[Game.spell].color
	_orb.material_override = Sculpt.crystal_material(color, 3.0)
	_orb_light.light_color = color


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.004
		pitch = clampf(pitch - event.relative.y * 0.003, -1.1, 0.35)


func _physics_process(delta: float) -> void:
	yaw += Input.get_axis("turn_right", "turn_left") * 2.4 * delta
	var input := Input.get_vector("left", "right", "forward", "back")
	var direction := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	var accel := 60.0 if is_on_floor() else 25.0
	velocity.x = move_toward(velocity.x, direction.x * SPEED, accel * delta)
	velocity.z = move_toward(velocity.z, direction.z * SPEED, accel * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP
		Game.sfx("jump", -14.0)
		Game.mark("jump")
	move_and_slide()
	_push_bodies()

	if direction.length() > 0.1:
		Game.mark("move")
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(direction.x, direction.z), 12.0 * delta)
		_bob += delta * 11.0
	_model.position.y = absf(sin(_bob)) * 0.05 if is_on_floor() else 0.0
	_model.rotation.x = lerpf(_model.rotation.x, 0.13 * direction.length(), 8.0 * delta)
	_model.rotation.z = sin(_bob) * 0.025 * direction.length()
	for material: ShaderMaterial in get_parent().terrain.grass_materials:
		material.set_shader_parameter("hero", global_position)

	_cooldown -= delta
	Game.read_spell_keys()
	if Input.is_action_pressed("cast") and _cooldown <= 0.0:
		cast()
	if global_position.y < -1.8:
		Game.message.emit("Plouf !")
		respawn()
	_move_camera()


func _move_camera() -> void:
	_pivot.global_position = global_position + Vector3.UP * 1.7
	_pivot.rotation = Vector3(pitch, yaw, 0)


func _push_bodies() -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as RigidBody3D
		if body and not body.freeze and hit.get_normal().y < 0.7:
			body.apply_impulse(-hit.get_normal() * 0.9, hit.get_position() - body.global_position)
			if body.is_in_group("crate"):
				Game.mark("push")


func respawn() -> void:
	global_position = spawn
	velocity = Vector3.ZERO


## Point visé : ennemi proche de l'axe de la caméra, sinon décor au centre.
func aim_point() -> Vector3:
	var forward := Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var best: Node3D
	var best_score := 0.88
	for enemy: Node3D in get_tree().get_nodes_in_group("enemy"):
		var to := enemy.global_position - global_position
		to.y = 0.0
		if to.length() < RANGE and flat.dot(to.normalized()) > best_score:
			best = enemy
			best_score = flat.dot(to.normalized())
	if best:
		return best.global_position + Vector3.UP * 0.7
	var from := _pivot.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * RANGE, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Caméra plongeante : sans cible, on tire droit devant plutôt qu'à ses pieds.
	if hit and from.distance_to(hit.position) > 9.0:
		return hit.position
	return global_position + flat * RANGE + Vector3.UP


func cast() -> void:
	var data: Dictionary = Game.SPELLS[Game.spell]
	_cooldown = data.cooldown
	var point := aim_point()
	var to := point - global_position
	_model.rotation.y = atan2(to.x, to.z)
	var origin := global_position + Vector3.UP * 1.3 + Vector3(to.x, 0, to.z).normalized() * 0.7
	Game.sfx(data.id, -10.0)
	if data.id == "bolt":
		get_parent().chain_lightning(origin, point)
		Game.mark("bolt")
		return
	if data.id == "fire":
		Game.mark("fire")
	var shot := Spell3D.new()
	shot.data = data
	shot.direction = (point - origin).normalized()
	get_parent().add_child(shot)
	shot.global_position = origin
