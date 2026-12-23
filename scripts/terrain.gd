class_name Terrain
extends StaticBody3D
## Île procédurale : relief, collisions, arbres et herbe à partir d'une graine.

const HALF := 42
## Zones aplanies : x, z, rayon, hauteur.
const SITES: Array[Vector4] = [
	Vector4(0, 0, 8, 2.0),      # départ
	Vector4(-18, 12, 8, 2.6),   # village
	Vector4(17, -7, 8, 2.2),    # fort
	Vector4(-13, -17, 7, 2.4),  # camp ennemi
]
const HILL := Vector2(17, 18)

const TREES := 135

var grass_materials: Array[ShaderMaterial] = []

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()


func _init(noise_seed := 11) -> void:
	_noise.seed = noise_seed
	_noise.frequency = 0.045
	_detail.seed = noise_seed + 1
	_detail.frequency = 0.18


func height(x: float, z: float) -> float:
	var h := 2.6 + _noise.get_noise_2d(x, z) * 3.2
	h += _detail.get_noise_2d(x, z) * 0.35
	var hill := exp(-Vector2(x, z).distance_squared_to(HILL) / 90.0)
	h += hill * (7.0 + _detail.get_noise_2d(x * 1.7, z * 1.7) * 1.6)
	for site in SITES:
		var d := Vector2(x, z).distance_to(Vector2(site.x, site.y))
		h = lerpf(site.w, h, smoothstep(site.z * 0.75, site.z * 1.6, d))
	var edge := Vector2(x, z).length() + _noise.get_noise_2d(x * 2.0, z * 2.0) * 5.0
	h = lerpf(h, -4.0, smoothstep(28.0, 39.0, edge))
	# Le fond plonge au bord : l'eau y devient opaque et rejoint l'horizon.
	return h - 16.0 * smoothstep(33.0, 41.0, Vector2(x, z).length())


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


func normal_at(x: float, z: float) -> Vector3:
	return Vector3(height(x - 0.4, z) - height(x + 0.4, z), 0.8, height(x, z - 0.4) - height(x, z + 0.4)).normalized()


func _ready() -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = _build_mesh(0.5)
	visual.material_override = Mats.terrain()
	add_child(visual)
	var collision := CollisionShape3D.new()
	collision.shape = _build_mesh(1.0).create_trimesh_shape()
	add_child(collision)
	_plant_trees()
	_scatter_rocks()
	_plant_grass()


func _build_mesh(cell: float) -> ArrayMesh:
	var n := int(HALF * 2 / cell)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in n + 1:
		for j in n + 1:
			var x := i * cell - HALF
			var z := j * cell - HALF
			vertices.append(ground(x, z))
			normals.append(normal_at(x, z))
	for i in n:
		for j in n:
			var a := i * (n + 1) + j
			var b := a + n + 1
			indices.append_array([a, b, b + 1, a, b + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _is_free(x: float, z: float, margin: float) -> bool:
	for site in SITES:
		if Vector2(x, z).distance_to(Vector2(site.x, site.y)) < site.z + margin:
			return false
	var h := height(x, z)
	return h > 1.4 and h < 7.5 and normal_at(x, z).y > 0.8


func _plant_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var meshes: Array[ArrayMesh] = [Sculpt.pine(1, 7.5), Sculpt.pine(2, 9.0), Sculpt.pine(3, 6.0), Sculpt.oak(4, 6.5), Sculpt.oak(5, 7.5)]
	var spots: Array = [[], [], [], [], []]
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < TREES and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-34, 34), rng.randf_range(-34, 34))
		if not _is_free(p.x, p.y, 2.2) or placed.any(func(q: Vector2) -> bool: return p.distance_to(q) < 2.3):
			continue
		placed.append(p)
		# Les feuillus poussent en bosquets, les sapins ailleurs.
		var broad := _noise.get_noise_2d(p.x * 1.4 + 80.0, p.y * 1.4) > 0.12
		var kind := rng.randi_range(3, 4) if broad else rng.randi_range(0, 2)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.2))
		spots[kind].append(Transform3D(basis, ground(p.x, p.y)))
		var trunk := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.35
		shape.height = 4.0
		trunk.shape = shape
		trunk.position = ground(p.x, p.y) + Vector3.UP * 1.5
		add_child(trunk)
	# Bosquets regroupés par secteur, pour ne dessiner que ceux à l'écran.
	for kind in meshes.size():
		var sectors := {}
		for spot: Transform3D in spots[kind]:
			sectors.get_or_add(Vector2i((Vector2(spot.origin.x, spot.origin.z) / 17.0).floor()), []).append(spot)
		for sector: Array in sectors.values():
			_multimesh(meshes[kind], sector)


func _scatter_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for variant in 4:
		var mesh := Sculpt.rock(30 + variant, 0.6 + variant * 0.1)
		var spots: Array = []
		for i in 60:
			var p := Vector2(rng.randf_range(-37, 37), rng.randf_range(-37, 37))
			var h := height(p.x, p.y)
			var shore := h < 1.3
			if h < -0.8 or not (shore or _is_free(p.x, p.y, 0.0)):
				continue
			var big := rng.randf() < (0.4 if shore else 0.15)
			var size := rng.randf_range(0.8, 1.7) if big else rng.randf_range(0.12, 0.4)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0)).scaled(Vector3.ONE * size)
			spots.append(Transform3D(basis, ground(p.x, p.y) - Vector3.UP * size * 0.15))
			if big:
				var collision := CollisionShape3D.new()
				var sphere := SphereShape3D.new()
				sphere.radius = size * 0.8
				collision.shape = sphere
				collision.position = ground(p.x, p.y) - Vector3.UP * size * 0.2
				add_child(collision)
		_multimesh(mesh, spots, Mats.pbr("rock", 0.45, Color(1.15, 1.1, 1.05)))


## Herbe découpée en parcelles : seules celles proches de la caméra sont dessinées.
func _plant_grass() -> void:
	const CHUNK := 9
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var tufts: Array[ArrayMesh] = [Sculpt.grass_tuft(1), Sculpt.grass_tuft(2),
		Sculpt.grass_tuft(3, Color(0.85, 0.75, 0.3, 1)), Sculpt.grass_tuft(4, Color(0.75, 0.72, 0.85, 1))]
	for tuft in tufts:
		grass_materials.append(tuft.surface_get_material(0))
	for cx in range(-36, 36, CHUNK):
		for cz in range(-36, 36, CHUNK):
			# 4 variantes proches, puis les mêmes visibles de loin.
			var spots: Array = [[], [], [], [], [], [], [], []]
			for i in 900:
				var x := cx + rng.randf() * CHUNK
				var z := cz + rng.randf() * CHUNK
				var h := height(x, z)
				if h < 1.25 or h > 7.0:
					continue
				var patch := _detail.get_noise_2d(x * 1.5, z * 1.5)
				if rng.randf() > 0.72 + patch * 1.3:
					continue
				var normal := normal_at(x, z)
				if normal.y < 0.84:
					continue
				var kind := rng.randi_range(0, 1)
				if rng.randf() < 0.03 + maxf(patch, 0.0) * 0.12:
					kind = 2 if _noise.get_noise_2d(x * 2.0, z * 2.0) > 0.0 else 3
				var size := rng.randf_range(0.7, 1.35) * (0.85 + patch * 0.6)
				var basis := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, rng.randf() * TAU)
				var far := 4 if rng.randf() < 0.35 else 0
				if far:
					size *= 1.25
				spots[kind + far].append(Transform3D(basis.scaled(Vector3.ONE * size), Vector3(x, h - 0.02, z)))
			for kind in 8:
				var node := _multimesh(tufts[kind % 4], spots[kind])
				if node:
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.visibility_range_end = 46.0 if kind >= 4 else 20.0
					node.visibility_range_end_margin = 5.0
					node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
					node.add_to_group("grass")


func _multimesh(mesh: Mesh, spots: Array, material: Material = null) -> MultiMeshInstance3D:
	if spots.is_empty():
		return null
	# Origine au centre du groupe, pour que la distance d'affichage soit juste.
	var center := Vector3.ZERO
	for spot: Transform3D in spots:
		center += spot.origin / spots.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i].translated(-center))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.position = center
	node.material_override = material
	add_child(node)
	return node
