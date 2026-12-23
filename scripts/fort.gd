class_name Fort
extends Node3D
## Fort en voxels : les blocs touchés se détachent, et ceux qui ne tiennent
## plus à rien tombent avec la physique Jolt.

signal opened

const SIZE := Vector3i(7, 4, 7)
const NEIGHBOURS: Array[Vector3i] = [
	Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]

var _blocks := {}
var _total := 0
var _opened := false


func _ready() -> void:
	var mesh := _bevelled_block()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * 0.98
	var stone := Mats.pbr("stone", 0.25, Color(1.1, 1.05, 1.0), true, true)
	var trim := Mats.pbr("stone", 0.5, Color(0.8, 0.72, 0.66), true, true)
	for x in SIZE.x:
		for z in SIZE.z:
			var edge := x == 0 or z == 0 or x == SIZE.x - 1 or z == SIZE.z - 1
			for y in SIZE.y + 1:
				var roof := y == SIZE.y - 1
				var battlement := y == SIZE.y and edge and (x + z) % 2 == 0
				if (y < SIZE.y and edge) or roof or battlement:
					_add_block(Vector3i(x, y, z), mesh, shape, trim if y >= SIZE.y - 1 else stone)
	_total = _blocks.size()


## Cube aux arêtes adoucies : les bords accrochent la lumière.
static func _bevelled_block() -> ArrayMesh:
	const H := 0.5
	const B := 0.045
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS: Array[float] = [-H, -H + B, H - B, H]
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			for i in 3:
				for j in 3:
					var quad: Array[Vector3] = []
					for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var p := Vector3.ZERO
						p[axis] = side * H
						p[(axis + 1) % 3] = STEPS[i + c.x]
						p[(axis + 2) % 3] = STEPS[j + c.y]
						quad.append(p)
					var order: Array = [0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]
					for k: int in order:
						var core := quad[k].clamp(Vector3.ONE * (B - H), Vector3.ONE * (H - B))
						var normal := (quad[k] - core).normalized()
						st.set_normal(normal)
						st.add_vertex(core + normal * B)
	return st.commit()


func _add_block(cell: Vector3i, mesh: Mesh, shape: Shape3D, material: Material) -> void:
	var body := RigidBody3D.new()
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	body.mass = 0.8
	body.position = Vector3(cell) + Vector3(-3, 0.5, -3)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	_blocks[cell] = body


func blast(pos: Vector3, radius: float, force: float) -> void:
	var hit := false
	for cell: Vector3i in _blocks.keys():
		var body: RigidBody3D = _blocks[cell]
		if body.global_position.distance_to(pos) < radius:
			_release(cell, (body.global_position - pos).normalized() * force)
			hit = true
	if not hit:
		return
	Game.mark("break")
	var held := {}
	var queue: Array[Vector3i] = []
	for cell: Vector3i in _blocks:
		if cell.y == 0:
			held[cell] = true
			queue.append(cell)
	while not queue.is_empty():
		var cell: Vector3i = queue.pop_back()
		for step in NEIGHBOURS:
			var next := cell + step
			if _blocks.has(next) and not held.has(next):
				held[next] = true
				queue.append(next)
	for cell: Vector3i in _blocks.keys():
		if not held.has(cell):
			_release(cell, Vector3.ZERO)
	if not _opened and _blocks.size() < _total * 0.93:
		_opened = true
		opened.emit()


func _release(cell: Vector3i, impulse: Vector3) -> void:
	var body: RigidBody3D = _blocks[cell]
	_blocks.erase(cell)
	body.freeze = false
	body.add_to_group("movable")
	body.apply_impulse(impulse, Vector3(randf(), randf(), randf()) * 0.3)
	var tween := body.create_tween()
	tween.tween_interval(randf_range(9.0, 14.0))
	tween.tween_property(body.get_child(0), "scale", Vector3.ONE * 0.01, 0.6)
	tween.tween_callback(body.queue_free)
