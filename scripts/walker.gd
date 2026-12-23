class_name Walker
extends CharacterBody3D
## Base des ennemis et villageois : suit le navmesh (Recast) et évite les autres.

var speed := 2.5
var slow_time := 0.0
var agent := NavigationAgent3D.new()
var model := Node3D.new()

var _push := Vector3.ZERO
var _repath := 0.0
var _bob := randf() * TAU


func _ready() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.3
	collision.shape = capsule
	collision.position.y = 0.65
	add_child(collision)
	add_child(model)
	agent.path_desired_distance = 0.7
	agent.target_desired_distance = 0.9
	agent.radius = 0.6
	agent.neighbor_distance = 5.0
	agent.max_neighbors = 8
	agent.max_speed = 6.0
	agent.avoidance_enabled = true
	agent.velocity_computed.connect(_on_velocity_computed)
	add_child(agent)


## À redéfinir : point visé, ou position actuelle pour rester sur place.
func pick_target() -> Vector3:
	return global_position


func push(impulse: Vector3) -> void:
	_push += impulse


func _physics_process(delta: float) -> void:
	slow_time = maxf(slow_time - delta, 0.0)
	_repath -= delta
	if _repath <= 0.0:
		_repath = randf_range(0.3, 0.5)
		agent.target_position = pick_target()
	var wanted := Vector3.ZERO
	if not agent.is_navigation_finished():
		wanted = agent.get_next_path_position() - global_position
		wanted.y = 0.0
		wanted = wanted.normalized() * speed * (0.25 if slow_time > 0.0 else 1.0)
	agent.velocity = wanted
	_bob += delta * wanted.length() * 3.0
	model.position.y = absf(sin(_bob)) * 0.05
	if wanted.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(wanted.x, wanted.z), 8.0 * delta)


func _on_velocity_computed(safe: Vector3) -> void:
	if not is_inside_tree():
		return
	var delta := get_physics_process_delta_time()
	var fall := 0.0 if is_on_floor() else velocity.y - 14.0 * delta
	velocity = Vector3(safe.x + _push.x, fall + _push.y, safe.z + _push.z)
	_push.y = 0.0
	_push = _push.move_toward(Vector3.ZERO, 25.0 * delta)
	move_and_slide()


static func part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	if glow > 0.0:
		node.material_override = Vfx.glow_material(color, glow)
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		node.material_override = material
	parent.add_child(node)
	return node


static func cone_mesh(top: float, bottom: float, h: float, segments := 8) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func ball_mesh(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh
