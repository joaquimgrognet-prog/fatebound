class_name Sculpt
## Modelage procédural : révolution, tubes, rochers, arbres, personnages.


## Volume de révolution avec plis de tissu. profile : (hauteur, rayon).
## COLOR.r = souplesse (bas du tissu), COLOR.g = creux des plis.
static func lathe(profile: Array[Vector2], sides := 40, folds := 0.0, fold_count := 9,
		ragged := 0.0, opening := 0.0, seed_value := 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := rng.randf() * TAU
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve := Curve2D.new()
	for i in profile.size():
		var prev := profile[maxi(i - 1, 0)]
		var next := profile[mini(i + 1, profile.size() - 1)]
		var tangent := (next - prev) / 6.0
		curve.add_point(profile[i], -tangent, tangent)
	const STEPS := 3
	var rings := (profile.size() - 1) * STEPS
	var top := profile[profile.size() - 1].x
	var bottom := profile[0].x
	var arc := TAU - opening
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.6
	for j in rings + 1:
		var point := curve.samplef(j / float(STEPS))
		var low := clampf(1.0 - (point.x - bottom) / maxf(top - bottom, 0.01), 0.0, 1.0)
		for i in sides + 1:
			var a := opening / 2.0 + arc * i / sides
			var pleat := sin(a * fold_count + phase) * 0.6 + sin(a * (fold_count * 1.7) + phase * 2.0) * 0.4
			var r := point.y * (1.0 + folds * low * pleat)
			r += noise.get_noise_3d(cos(a), point.x * 1.5, sin(a)) * folds * 0.35 * point.y
			var y := point.x
			if j == 0:
				y -= ragged * (noise.get_noise_2d(a * 5.0, 3.0) + 0.5)
			st.set_color(Color(low * low, clampf(0.6 + pleat * 0.4 * low + 0.2 * (1.0 - low), 0, 1), 0))
			st.set_uv(Vector2(a / TAU * 3.0, point.x * 1.3))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(sin(a) * r, y, cos(a) * r))
	for j in rings:
		for i in sides:
			var k := j * (sides + 1) + i
			for index: int in [k, k + sides + 1, k + 1, k + 1, k + sides + 1, k + sides + 2]:
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Tube le long de points, avec un rayon par point.
static func tube(points: PackedVector3Array, radii: PackedFloat32Array, sides := 10, bumps := 0.0,
		uv_scale := Vector2(2, 1), st: SurfaceTool = null) -> SurfaceTool:
	var first := st == null
	if first:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.0
	var ring: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var vs := PackedFloat32Array()
	for j in points.size():
		var dir := (points[mini(j + 1, points.size() - 1)] - points[maxi(j - 1, 0)]).normalized()
		var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(dir)
		if j > 0:
			length += points[j].distance_to(points[j - 1])
		vs.append(length)
		var circle := PackedVector3Array()
		var ns := PackedVector3Array()
		for i in sides + 1:
			var a := TAU * i / sides
			var out := side * cos(a) + up * sin(a)
			circle.append(points[j] + out * radii[j] * (1.0 + bumps * sin(a * 3.0 + j) + bumps * sin(a * 5.0 - j * 1.7)))
			ns.append(out)
		ring.append(circle)
		normals.append(ns)
	for j in points.size() - 1:
		for i in sides:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
				st.set_color(Color(0, 1, 0, 1))
				st.set_normal(normals[j + c.x][i + c.y])
				st.set_uv(Vector2(float(i + c.y) / sides, vs[j + c.x]) * uv_scale)
				st.add_vertex(ring[j + c.x][i + c.y])
	return st


static func tube_mesh(points: PackedVector3Array, radii: PackedFloat32Array, sides := 10, bumps := 0.0) -> ArrayMesh:
	var st := tube(points, radii, sides, bumps)
	st.generate_tangents()
	return st.commit()


static func rock(seed_value: int, squash := 0.7) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.55
	noise.fractal_octaves = 4
	var facets := FastNoiseLite.new()
	facets.seed = seed_value + 9
	facets.noise_type = FastNoiseLite.TYPE_CELLULAR
	facets.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	facets.frequency = 0.7
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 13
	var arrays := sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in vertices:
		var r := 0.85 + noise.get_noise_3dv(v) * 0.75 + facets.get_noise_3dv(v) * 0.25
		var p := v * r
		p.y *= squash
		st.set_smooth_group(0)
		st.add_vertex(p)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		st.add_index(index)
	st.generate_normals()
	return st.commit()


## Carte de feuillage : quad courbé, normales orientées depuis le cœur de l'arbre.
static func _card(st: SurfaceTool, base: Vector3, dir: Vector3, side: Vector3, length: float, width: float,
		droop: float, center: Vector3, shade: float, bend: float) -> void:
	const SEGMENTS := 2
	var rows: Array[PackedVector3Array] = []
	for i in SEGMENTS + 1:
		var k := float(i) / SEGMENTS
		var p := base + dir * length * k + Vector3.DOWN * droop * k * k * length
		rows.append(PackedVector3Array([p - side * width / 2.0, p + side * width / 2.0]))
	for i in SEGMENTS:
		for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
			var p := rows[i + c.x][c.y]
			var k := float(i + c.x) / SEGMENTS
			st.set_color(Color(bend * (0.3 + 0.7 * k), shade * (0.62 + 0.45 * k), 0))
			st.set_normal(((p - center).normalized() + Vector3.UP * 0.35).normalized())
			st.set_uv(Vector2(float(c.y), 1.0 - k))
			st.add_vertex(p)


static func pine(seed_value: int, height: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 9:
		var k := i / 8.0
		points.append(Vector3(sin(k * 2.0 + seed_value) * 0.1, -0.4 + k * height, cos(k * 3.0) * 0.08))
		radii.append((0.26 * (1.0 - k) + 0.02) * (1.7 if i == 0 else 1.0) * height / 8.0)
	var trunk := tube(points, radii, 10, 0.05)
	trunk.generate_tangents()
	trunk.set_material(Mats.pbr("bark", 0.9, Color(1.1, 1.0, 0.95), false))
	var mesh := trunk.commit()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var whorls := 15
	for j in whorls:
		var k := j / float(whorls - 1)
		var y := height * lerpf(0.16, 0.95, pow(k, 0.92))
		var reach := height * (0.27 * pow(1.0 - k, 0.8) + 0.035)
		var count := 8 if k < 0.6 else 5
		for i in count:
			var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / count + j * 1.3
			var lift := lerpf(-0.12, 0.75, k * k) + rng.randf_range(-0.12, 0.12)
			var dir := Vector3(cos(a), lift, sin(a)).normalized()
			var side := dir.cross(Vector3.UP).normalized().rotated(dir, rng.randf_range(-0.5, 0.5))
			var l := reach * rng.randf_range(0.8, 1.2)
			_card(st, Vector3(0, y, 0), dir, side, l, l * 0.92, 0.28 * (1.0 - k), Vector3(0, y - 0.8, 0),
				rng.randf_range(0.75, 1.1), 1.0)
	# Pointe.
	for a: float in [0.0, 1.05, 2.1]:
		_card(st, Vector3(0, height * 0.86, 0), Vector3.UP, Vector3(cos(a), 0, sin(a)), height * 0.17, height * 0.1, 0, Vector3(0, height * 0.7, 0), 1.0, 1.0)
	st.set_material(Mats.foliage("pine", Color(1.15, 1.15, 0.95)))
	return st.commit(mesh)


static func oak(seed_value: int, height: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var trunk: SurfaceTool = null
	var ends: Array[Vector3] = []
	var fork := Vector3(rng.randf_range(-0.3, 0.3), height * 0.38, rng.randf_range(-0.3, 0.3))
	var body := PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0, 0.15, 0), Vector3(fork.x * 0.2, height * 0.12, 0.05), fork * Vector3(0.7, 0.7, 0.7), fork])
	trunk = tube(body, PackedFloat32Array([0.55, 0.36, 0.27, 0.23, 0.2]), 12, 0.08, Vector2(2, 0.8))
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var reach := height * rng.randf_range(0.2, 0.34)
		var top := height * rng.randf_range(0.6, 0.92)
		var end := fork + out * reach + Vector3.UP * (top - fork.y)
		var middle := fork.lerp(end, 0.5) + out * 0.35 + Vector3.DOWN * 0.1
		tube(PackedVector3Array([fork - Vector3.UP * 0.15, middle, end]), PackedFloat32Array([0.15, 0.085, 0.02]), 7, 0.05, Vector2(1, 0.8), trunk)
		ends.append(end)
		ends.append(middle + out * 0.3 + Vector3.UP * 0.4)
	ends.append(Vector3(0, height * 0.92, 0))
	trunk.generate_tangents()
	trunk.set_material(Mats.pbr("bark", 0.9, Color(1.25, 1.15, 1.05), false))
	var mesh := trunk.commit()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0, height * 0.6, 0)
	for end in ends:
		for i in 11:
			var offset := Vector3(rng.randfn(), rng.randfn() * 0.75, rng.randfn()) * height * 0.075
			var p := end + offset
			var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var side := dir.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized()
			var size := height * rng.randf_range(0.17, 0.26)
			var shade := clampf(0.55 + (p - center).length() / height * 1.3, 0.5, 1.15)
			_card(st, p - dir * size / 2.0, dir, side, size, size, 0.12, center, shade, 0.8)
	st.set_material(Mats.foliage("leaves", Color(1.2, 1.15, 0.9)))
	return st.commit(mesh)


## Touffe d'herbe : 9 brins effilés et courbés.
static func grass_tuft(seed_value: int, flower := Color(0, 0, 0, 0)) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf() * 0.17
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0, sin(yaw))
		var lean := Vector3(-side.z, 0, side.x) * rng.randf_range(0.03, 0.2)
		var h := rng.randf_range(0.2, 0.44)
		var width := rng.randf_range(0.009, 0.016)
		var normal := side.cross(Vector3.UP)
		var rows: Array[Vector3] = []
		for j in 4:
			var k := j / 3.0
			rows.append(root + Vector3.UP * h * (k - k * k * 0.12) + lean * k * k)
		for j in 3:
			var w0 := width * (1.0 - j / 3.0 * 0.8)
			var w1 := width * (1.0 - (j + 1) / 3.0 * 0.95)
			for v: Array in [[rows[j] - side * w0, j], [rows[j] + side * w0, j], [rows[j + 1] - side * w1, j + 1],
					[rows[j] + side * w0, j], [rows[j + 1] + side * w1, j + 1], [rows[j + 1] - side * w1, j + 1]]:
				st.set_color(Color(0, 0, 0, 0))
				st.set_uv(Vector2(0, v[1] / 3.0))
				st.set_normal(normal)
				st.add_vertex(v[0])
		if flower.a > 0.0 and i < 4:
			var top := rows[3]
			for p in 6:
				var b := TAU * p / 6.0
				var petal := Vector3(cos(b), 0.25, sin(b)) * 0.05
				var across := Vector3(-sin(b), 0, cos(b)) * 0.02
				for v: Vector3 in [top, top + petal + across, top + petal - across]:
					st.set_color(flower)
					st.set_uv(Vector2(0, 0.9))
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
	st.set_material(Mats.shader(Mats.GRASS))
	return st.commit()


static func node(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


static func ball(radius: float, squash := 1.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * squash
	mesh.radial_segments = 16
	mesh.rings = 9
	return mesh


static func crystal(radius: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 6:
		var a := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * radius
		var b := Vector3(cos(TAU * (i + 1) / 6.0), 0, sin(TAU * (i + 1) / 6.0)) * radius
		var up := Vector3.UP * height * 0.22
		for v: Vector3 in [Vector3.UP * height * 0.6, b + up, a + up, a + up, b + up, a - up,
				b + up, b - up, a - up, a - up, b - up, Vector3.DOWN * height * 0.45]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func crystal_material(color: Color, energy := 1.6) -> ShaderMaterial:
	return Mats.shader("shader_type spatial;
uniform vec4 color : source_color;
uniform float energy;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = color.rgb * 0.5;
	METALLIC = 0.1;
	ROUGHNESS = 0.08;
	EMISSION = color.rgb * energy * (0.35 + f * 1.4);
}", {"color": color, "energy": energy})


## Silhouette encapuchonnée commune au mage, aux villageois et aux ombres.
## Renvoie les nœuds utiles à l'animation.
static func hooded(parent: Node3D, robe: Color, mantle: Color, options := {}) -> Dictionary:
	var wraith: bool = options.get("wraith", false)
	var seed_value: int = options.get("seed", 1)
	var robe_mat := Mats.cloth(robe, 1.0)
	var mantle_mat := Mats.cloth(mantle, 0.8)
	var out := {"materials": [robe_mat, mantle_mat]}
	var skirt: Array[Vector2] = [Vector2(0.02, 0.44), Vector2(0.3, 0.35), Vector2(0.62, 0.25), Vector2(0.9, 0.185), Vector2(1.12, 0.215), Vector2(1.34, 0.2), Vector2(1.44, 0.08)]
	node(parent, lathe(skirt, 44, 0.16, 11, 0.3 if wraith else 0.04, 0.0, seed_value), robe_mat)
	# Mantelet et cape ouverte à l'avant.
	var cape: Array[Vector2] = [Vector2(0.12, 0.5), Vector2(0.5, 0.4), Vector2(0.95, 0.31), Vector2(1.28, 0.27), Vector2(1.42, 0.17), Vector2(1.5, 0.12)]
	node(parent, lathe(cape, 48, 0.13, 8, 0.4 if wraith else 0.06, 2.3, seed_value + 1), mantle_mat)
	var collar: Array[Vector2] = [Vector2(1.16, 0.31), Vector2(1.3, 0.275), Vector2(1.42, 0.18), Vector2(1.5, 0.12)]
	node(parent, lathe(collar, 48, 0.1, 9, 0.1 if wraith else 0.02, 0.5, seed_value + 2), mantle_mat)
	# Capuche : creuse et ouverte vers l'avant.
	var hood: Array[Vector2] = [Vector2(1.4, 0.15), Vector2(1.5, 0.185), Vector2(1.64, 0.2), Vector2(1.78, 0.165), Vector2(1.87, 0.09), Vector2(1.93, 0.012)]
	var hood_node := node(parent, lathe(hood, 40, 0.05, 5, 0.0, 1.9, seed_value + 3), mantle_mat, Vector3(0, -0.02, 0.27), Vector3(-0.16, 0, 0))
	out["hood"] = hood_node
	if not wraith:
		var gold := Mats.metal(Color(0.95, 0.68, 0.3), 0.35)
		var belt := TorusMesh.new()
		belt.inner_radius = 0.17
		belt.outer_radius = 0.215
		node(parent, belt, Mats.pbr("wood", 2.0, Color(0.5, 0.35, 0.28), true, true), Vector3(0, 0.9, 0)).scale.y = 1.6
		node(parent, ball(0.042, 0.8), gold, Vector3(0, 0.9, 0.21))
		node(parent, ball(0.035), gold, Vector3(0, 1.33, 0.205))
	return out


## Bras drapé : épaule, coude, main. Renvoie le pivot à l'épaule.
static func arm(parent: Node3D, side: float, elbow: Vector3, hand: Vector3, sleeve: Material, skin: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.2, 1.3, 0.02)
	parent.add_child(pivot)
	node(pivot, tube_mesh(PackedVector3Array([Vector3.ZERO, elbow * 0.5, elbow, elbow.lerp(hand, 0.55), elbow.lerp(hand, 0.88)]),
		PackedFloat32Array([0.075, 0.082, 0.078, 0.092, 0.125]), 16, 0.03), sleeve)
	node(pivot, tube_mesh(PackedVector3Array([elbow, elbow.lerp(hand, 0.9), hand]), PackedFloat32Array([0.03, 0.026, 0.03]), 8), skin)
	node(pivot, ball(0.048, 1.15), skin, hand)
	for i in 4:
		var start := hand + Vector3(0, 0.03 - i * 0.02, 0.02)
		node(pivot, tube_mesh(PackedVector3Array([start, start + Vector3(-side * 0.025, 0, 0.045), start + Vector3(-side * 0.055, 0, 0.03)]),
			PackedFloat32Array([0.013, 0.012, 0.008]), 6), skin)
	return pivot
