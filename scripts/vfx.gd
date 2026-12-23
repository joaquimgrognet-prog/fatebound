class_name Vfx
## Effets de particules, d'éclairs et de lumière, créés en code.


static func burst(parent: Node3D, pos: Vector3, spell_id: String, scale := 1.0) -> void:
	match spell_id:
		"fire":
			_particles(parent, pos, 24, 0.35, 4.0 * scale, 0.9 * scale, 2.0,
				[Color(1, 0.95, 0.6), Color(1, 0.45, 0.08), Color(0.5, 0.06, 0.02, 0)])
			_particles(parent, pos, 26, 0.55, 5.0 * scale, 1.5 * scale, 2.0,
				[Color(1.0, 0.85, 0.5), Color(1, 0.32, 0.04), Color(0.3, 0.03, 0.01, 0)])
			_particles(parent, pos + Vector3.UP * 0.4, 20, 2.2, 3.0 * scale, 1.9 * scale, 1.6,
				[Color(0.13, 0.11, 0.1, 0.0), Color(0.12, 0.1, 0.1, 0.55), Color(0.2, 0.19, 0.19, 0)], false)
			_particles(parent, pos, 40, 1.6, 11.0 * scale, 0.09 * scale, -5.0,
				[Color(1, 0.8, 0.4), Color(1, 0.4, 0.05), Color(1, 0.2, 0, 0)])
			flash(parent, pos, Color(1, 0.55, 0.2), 9.0 * scale)
			ring(parent, pos, Color(1, 0.5, 0.15), 3.2 * scale)
		"ice":
			_particles(parent, pos, 34, 0.8, 6.0 * scale, 0.3 * scale, -9.0,
				[Color(1, 1, 1), Color(0.4, 0.85, 1), Color(0.2, 0.5, 1, 0)])
			_ice_spikes(parent, pos, scale)
			flash(parent, pos, Color(0.4, 0.8, 1), 6.0 * scale)
		"bolt":
			_particles(parent, pos, 26, 0.45, 9.0 * scale, 0.2 * scale, 0.0,
				[Color(1, 1, 1), Color(0.75, 0.5, 1), Color(0.4, 0.2, 1, 0)])
			flash(parent, pos, Color(0.7, 0.5, 1), 8.0 * scale)
		"shard":
			_particles(parent, pos, 40, 1.1, 5.0 * scale, 0.25 * scale, 1.0,
				[Color(1, 1, 0.8), Color(1, 0.8, 0.25), Color(1, 0.6, 0.1, 0)])
			ring(parent, pos, Color(1, 0.85, 0.35), 3.0 * scale)


static func glow_material(color: Color, energy := 2.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


## Traînée attachée à un projectile.
static func trail(color: Color, additive := true) -> CPUParticles3D:
	var p := _make_particles(28, 0.45, 0.6, 0.34,
		[color.lightened(0.5) if additive else Color(color, 0.7), color, Color(color, 0)], additive)
	p.one_shot = false
	p.explosiveness = 0.0
	p.gravity = Vector3.ZERO
	return p


static func lightning(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var mesh := ImmediateMesh.new()
	var side := (to - from).cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var up := side.cross((to - from).normalized())
	for strand in 3:
		var width := 0.09 if strand == 0 else 0.035
		var jitter := 0.35 if strand == 0 else 0.75
		var points := PackedVector3Array()
		for i in 13:
			var k := i / 12.0
			var amount := jitter * sin(k * PI)
			points.append(from.lerp(to, k)
				+ side * randf_range(-amount, amount) + up * randf_range(-amount, amount))
		for axis: Vector3 in [side, up]:
			mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for point in points:
				mesh.surface_add_vertex(point - axis * width)
				mesh.surface_add_vertex(point + axis * width)
			mesh.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := _unshaded(Color(0.88, 0.75, 1))
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	parent.add_child(node)
	var tween := node.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, 0.28)
	tween.tween_callback(node.queue_free)


static func flash(parent: Node3D, pos: Vector3, color: Color, size: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 7.0
	light.omni_range = size
	parent.add_child(light)
	light.global_position = pos + Vector3.UP * 0.5
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.4)
	tween.tween_callback(light.queue_free)


static func ring(parent: Node3D, pos: Vector3, color: Color, size: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.ring_segments = 6
	var node := MeshInstance3D.new()
	node.mesh = torus
	var material := _unshaded(color)
	node.material_override = material
	parent.add_child(node)
	node.global_position = pos
	node.scale = Vector3.ONE * 0.2
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(size, size * 0.5, size), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_callback(node.queue_free)


static func _ice_spikes(parent: Node3D, pos: Vector3, scale: float) -> void:
	for i in 7:
		var node := MeshInstance3D.new()
		node.mesh = Sculpt.crystal(randf_range(0.1, 0.18) * scale, randf_range(1.1, 2.0) * scale)
		node.material_override = Sculpt.crystal_material(Color(0.35, 0.75, 1), 0.9)
		parent.add_child(node)
		var angle := TAU * i / 7.0
		var out := Vector3(cos(angle), 0, sin(angle))
		node.global_position = pos + out * 0.45 * scale
		node.rotation = Vector3(out.z * 0.6, 0, -out.x * 0.6)
		node.scale = Vector3.ONE * 0.05
		var tween := node.create_tween()
		tween.tween_property(node, "scale", Vector3.ONE, 0.12).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.6)
		tween.tween_property(node, "scale", Vector3.ONE * 0.02, 0.35)
		tween.tween_callback(node.queue_free)


static func _particles(parent: Node3D, pos: Vector3, amount: int, life: float, speed: float,
		size: float, gravity: float, colors: Array, additive := true) -> void:
	var p := _make_particles(amount, life, speed, size, colors, additive)
	p.gravity = Vector3(0, gravity, 0)
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.emitting = true


static func _make_particles(amount: int, life: float, speed: float, size: float,
		colors: Array, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -60.0
	p.angular_velocity_max = 60.0
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.45))
	growth.add_point(Vector2(0.3, 0.9))
	growth.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = growth
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := _unshaded(Color.WHITE)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = Mats.tex("puff") if size > 0.33 else soft_dot()
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = material
	p.mesh = quad
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(range(colors.size()).map(
		func(i: int) -> float: return i / float(colors.size() - 1)))
	gradient.colors = PackedColorArray(colors)
	p.color_ramp = gradient
	return p


static var _dot: GradientTexture2D


static func soft_dot() -> GradientTexture2D:
	if _dot == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		_dot = GradientTexture2D.new()
		_dot.gradient = gradient
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(0.5, 0.0)
		_dot.width = 64
		_dot.height = 64
	return _dot


static func _unshaded(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	return material
