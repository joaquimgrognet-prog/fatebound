class_name World3DScene
extends Node3D
## L'île : terrain, navigation, village, fort, ennemis, éclats et portail.

signal portal_entered

const MAX_ENEMIES := 24

var terrain := Terrain.new()
var region := NavigationRegion3D.new()
var fort := Fort.new()
var player := Player3D.new()
var village := Vector3.ZERO
var night := false

var _camp := Vector3.ZERO
var _sun := DirectionalLight3D.new()
var _environment := Environment.new()
var _sky: ShaderMaterial
var _night_mix := 0.0
var _lamps: Array[OmniLight3D] = []
var _obstacle := NavigationObstacle3D.new()
var _path_mesh := ImmediateMesh.new()
var _portal: Area3D
var _respawn := 0.0


func _ready() -> void:
	_build_light()
	_build_water()
	add_child(region)
	region.add_child(terrain)
	village = terrain.ground(-18, 12)
	_camp = terrain.ground(-13, -17)
	_build_fort()
	_build_village()
	_bake_navigation()
	_build_crates()

	player.spawn = terrain.ground(0, 4) + Vector3.UP * 0.2
	player.position = player.spawn
	add_child(player)
	Game.player_died.connect(_on_player_died)

	for i in 14:
		var villager := Villager.new()
		villager.position = village + Vector3(randf_range(-6, 6), 0.4, randf_range(-6, 6))
		add_child(villager)
	for i in 5:
		spawn_enemy(false)
	add_shard(terrain.ground(17, 18) + Vector3.UP * 1.2)
	add_shard(terrain.ground(17, -7) + Vector3.UP * 1.0)
	add_shard(_camp + Vector3.UP * 1.0)

	var paths := MeshInstance3D.new()
	paths.mesh = _path_mesh
	paths.material_override = Vfx.glow_material(Color(1, 0.25, 0.2), 1.5)
	paths.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paths)


func _build_light() -> void:
	_sky = Mats.shader(Mats.SKY)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := _environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_aerial_perspective = 0.7
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.0016
	env.volumetric_fog_albedo = Color(1, 0.96, 0.9)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.25
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.6
	env.tonemap_exposure = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.18
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	_sun.rotation_degrees = Vector3(-27, 128, 0)
	_sun.light_angular_distance = 0.6
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.3
	_sun.directional_shadow_max_distance = 75.0
	add_child(_sun)
	_blend_night(0.0)
	apply_quality(Game.quality)


## 0 = léger, 1 = élevé, 2 = cinéma (illumination globale et brume volumétrique).
func apply_quality(level: int) -> void:
	for lamp in _lamps:
		lamp.shadow_enabled = level >= 2
	_environment.ssao_enabled = level >= 1
	_environment.ssil_enabled = level >= 2
	_environment.sdfgi_enabled = level >= 2
	_environment.volumetric_fog_enabled = level >= 1
	get_tree().call_group("grass", "set_visible", level >= 1)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == 1 else DirectionalLight3D.SHADOW_ORTHOGONAL
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]


## k = 0 : fin d'après-midi dorée ; k = 1 : clair de lune.
func _blend_night(k: float) -> void:
	_night_mix = k
	_sun.light_energy = lerpf(2.9, 0.6, k)
	_sun.light_color = Color(1, 0.84, 0.66).lerp(Color(0.5, 0.66, 1), k)
	_environment.ambient_light_energy = lerpf(1.7, 1.1, k)
	_environment.fog_light_color = Color(0.66, 0.68, 0.72).lerp(Color(0.035, 0.06, 0.13), k)
	_environment.volumetric_fog_density = lerpf(0.0045, 0.012, k)
	_sky.set_shader_parameter("night", k)
	_sky.set_shader_parameter("zenith", Color(0.07, 0.22, 0.55).lerp(Color(0.006, 0.014, 0.05), k))
	_sky.set_shader_parameter("horizon", Color(0.66, 0.7, 0.76).lerp(Color(0.05, 0.085, 0.18), k))
	_sky.set_shader_parameter("cloud_lit", Color(1, 0.85, 0.7).lerp(Color(0.1, 0.14, 0.25), k))
	_sky.set_shader_parameter("cloud_dark", Color(0.42, 0.4, 0.5).lerp(Color(0.015, 0.025, 0.06), k))
	for lamp in _lamps:
		lamp.light_energy = lerpf(1.2, 4.5, k)


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(130, 130)
	plane.subdivide_width = 90
	plane.subdivide_depth = 90
	var material := Mats.shader(Mats.WATER, {"ripple": Mats.tex("water_n")})
	Sculpt.node(self, plane, material, Vector3(0, 0.25, 0))
	# Couronne lointaine jusqu'à l'horizon.
	for i in 4:
		var strip := PlaneMesh.new()
		strip.size = Vector2(1330, 600) if i < 2 else Vector2(600, 130)
		var offset := 365.0 * (1.0 if i % 2 == 0 else -1.0)
		Sculpt.node(self, strip, material, Vector3(0, 0.25, offset) if i < 2 else Vector3(offset, 0.25, 0))


func _build_fort() -> void:
	fort.position = terrain.ground(17, -7) - Vector3.UP * 0.1
	add_child(fort)
	fort.opened.connect(_on_fort_opened)
	# Tant que le fort est fermé, son emprise est exclue du navmesh.
	_obstacle.vertices = PackedVector3Array([
		Vector3(-3.6, 0, -3.6), Vector3(3.6, 0, -3.6), Vector3(3.6, 0, 3.6), Vector3(-3.6, 0, 3.6)])
	_obstacle.height = 6.0
	_obstacle.affect_navigation_mesh = true
	_obstacle.carve_navigation_mesh = true
	_obstacle.avoidance_enabled = false
	_obstacle.position = fort.position - Vector3.UP
	region.add_child(_obstacle)


func _on_fort_opened() -> void:
	_obstacle.queue_free()
	await _obstacle.tree_exited
	_bake_navigation(true)
	Game.message.emit("Le fort cède ! Chemins recalculés")


func _build_village() -> void:
	for i in 5:
		var angle := TAU * i / 5.0 + 0.3
		var body := StaticBody3D.new()
		body.position = terrain.ground(village.x + cos(angle) * 9.5, village.z + sin(angle) * 9.5)
		body.rotation.y = -angle - PI / 2.0
		var box := BoxShape3D.new()
		box.size = Vector3(3, 5, 2.6)
		var collision := CollisionShape3D.new()
		collision.shape = box
		body.add_child(collision)
		region.add_child(body)
		_dress_house(body)
	for spot: Vector3 in [village, _camp + Vector3(3, 0, 3), terrain.ground(4, -2)]:
		for i in 9:
			var a := TAU * i / 9.0
			Sculpt.node(self, Sculpt.rock(60 + i % 3), Mats.pbr("rock", 1.2), spot + Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), Vector3(0, a * 3, 0)).scale = Vector3.ONE * 0.16
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			var foot := Vector3(cos(a) * 0.38, 0.05, sin(a) * 0.38)
			Sculpt.node(self, Sculpt.tube_mesh(PackedVector3Array([foot, Vector3(-foot.x * 0.15, 0.5, -foot.z * 0.15)]), PackedFloat32Array([0.075, 0.06]), 8, 0.06), Mats.pbr("bark", 1.4), spot)
		var flame := Vfx.trail(Color(1, 0.36, 0.06))
		flame.amount = 30
		flame.lifetime = 0.8
		flame.gravity = Vector3(0, 4, 0)
		flame.scale_amount_max = 2.4
		flame.position = spot + Vector3.UP * 0.45
		add_child(flame)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1, 0.6, 0.25)
		lamp.light_energy = 1.2
		lamp.shadow_enabled = false
		lamp.omni_range = 13.0
		lamp.position = spot + Vector3.UP * 1.8
		add_child(lamp)
		_lamps.append(lamp)


## Maison à colombages : soubassement, crépi, poutres, toit de tuiles.
func _dress_house(body: Node3D) -> void:
	var beam := Mats.pbr("wood", 1.1, Color(0.55, 0.45, 0.38), true, true)
	var box := func(size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> void:
		var mesh := BoxMesh.new()
		mesh.size = size
		Sculpt.node(body, mesh, material, pos, rot)
	box.call(Vector3(3.12, 1.4, 2.72), Vector3(0, -0.1, 0), Mats.pbr("stone", 0.55, Color.WHITE, true, true))
	box.call(Vector3(3, 2.2, 2.6), Vector3(0, 1.5, 0), Mats.pbr("plaster", 0.5, Color.WHITE, true, true))
	var gable := PrismMesh.new()
	gable.size = Vector3(2.6, 1.5, 2.96)
	Sculpt.node(body, gable, Mats.pbr("plaster", 0.5, Color.WHITE, true, true), Vector3(0, 3.33, 0), Vector3(0, PI / 2, 0))
	for x: float in [-1.48, -0.5, 0.5, 1.48]:
		for z: float in [-1.29, 1.29]:
			box.call(Vector3(0.15, 2.2, 0.12), Vector3(x, 1.5, z), beam)
	for y: float in [0.62, 1.55, 2.56]:
		for z: float in [-1.29, 1.29]:
			box.call(Vector3(3.1, 0.14, 0.13), Vector3(0, y, z), beam)
		for x: float in [-1.49, 1.49]:
			box.call(Vector3(0.13, 0.14, 2.7), Vector3(x, y, 0), beam)
	for z: float in [-1.0, 1.0]:
		var angle := atan2(1.5, 1.3)
		box.call(Vector3(3.7, 0.13, 2.4), Vector3(0, 3.3, z * 0.72), Mats.pbr("roof", 4.5, Color.WHITE, false), Vector3(z * angle, 0, 0))
	box.call(Vector3(3.75, 0.14, 0.2), Vector3(0, 4.14, 0), beam)
	box.call(Vector3(0.5, 1.9, 0.5), Vector3(0.95, 3.9, -0.55), Mats.pbr("stone", 0.8, Color(0.9, 0.85, 0.8), true, true))
	for z: float in [-1.0, 1.0]:
		box.call(Vector3(0.75, 1.75, 0.1), Vector3(0, 0.75, z * 1.34), beam)
		for x: float in [-0.98, 0.98]:
			box.call(Vector3(0.52, 0.62, 0.06), Vector3(x, 2.05, z * 1.29), Vfx.glow_material(Color(1, 0.55, 0.2), 2.2))
			for bar: Vector3 in [Vector3(0.05, 0.62, 0.1), Vector3(0.52, 0.05, 0.1)]:
				box.call(bar, Vector3(x, 2.05, z * 1.3), beam)


func _bake_navigation(threaded := false) -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.5
	mesh.agent_max_climb = 0.5
	mesh.agent_max_slope = 42.0
	mesh.filter_baking_aabb = AABB(Vector3(-42, 0.4, -42), Vector3(84, 20, 84))
	region.navigation_mesh = mesh
	region.bake_navigation_mesh(threaded)


func _build_crates() -> void:
	for i in 10:
		var layer := 0 if i < 4 else (1 if i < 7 else (2 if i < 9 else 3))
		var column: int = [0, 1, 2, 3, 0, 1, 2, 0, 1, 0][i]
		var body := RigidBody3D.new()
		body.mass = 0.6
		body.add_to_group("movable")
		body.add_to_group("crate")
		body.position = terrain.ground(-2, -3.5) + Vector3(column * 1.03 + layer * 0.5, 0.5 + layer * 1.01, 0)
		var box := BoxShape3D.new()
		var collision := CollisionShape3D.new()
		collision.shape = box
		body.add_child(collision)
		_dress_crate(body)
		add_child(body)


func _dress_crate(body: Node3D) -> void:
	var core := BoxMesh.new()
	core.size = Vector3.ONE * 0.93
	Sculpt.node(body, core, Mats.pbr("wood", 1.0, Color(1.15, 1.05, 0.95), true, true))
	var frame := Mats.pbr("wood", 1.7, Color(0.75, 0.62, 0.52), true, true)
	for axis in 3:
		for u: float in [-0.445, 0.445]:
			for v: float in [-0.445, 0.445]:
				var bar := BoxMesh.new()
				bar.size = Vector3.ONE * 0.11
				bar.size[axis] = 1.0
				var pos := Vector3.ZERO
				pos[(axis + 1) % 3] = u
				pos[(axis + 2) % 3] = v
				Sculpt.node(body, bar, frame, pos)


func spawn_enemy(hunting: bool, at := Vector3.INF) -> Enemy3D:
	var enemy := Enemy3D.new()
	if at == Vector3.INF:
		var spot := _camp + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		at = terrain.ground(spot.x, spot.z)
	enemy.position = at + Vector3.UP * 0.3
	enemy.target = player
	enemy.hunting = hunting
	add_child(enemy)
	return enemy


func summon_horde() -> void:
	Game.mark("horde")
	Game.message.emit("Une horde approche !")
	for i in 10:
		if get_tree().get_nodes_in_group("enemy").size() < MAX_ENEMIES:
			spawn_enemy(true)


func set_night(value: bool, duration := 1.5) -> void:
	night = value
	create_tween().tween_method(_blend_night, _night_mix, 1.0 if night else 0.0, duration)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("horde"):
		summon_horde()
	if Input.is_action_just_pressed("night"):
		Game.mark("night")
		set_night(not night)
	if player.global_position.distance_to(village) < 7.0:
		Game.mark("crowd")
	_respawn -= delta
	if _respawn <= 0.0:
		_respawn = 6.0
		if get_tree().get_nodes_in_group("enemy").size() < 5:
			spawn_enemy(false)
	_draw_paths()


func _draw_paths() -> void:
	_path_mesh.clear_surfaces()
	if not Game.show_paths:
		return
	for enemy: Enemy3D in get_tree().get_nodes_in_group("enemy"):
		var path := enemy.agent.get_current_navigation_path()
		if path.size() < 2:
			continue
		_path_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in path.size() - 1:
			var a := path[i] + Vector3.UP * 0.35
			var b := path[i + 1] + Vector3.UP * 0.35
			var side := (b - a).cross(Vector3.UP).normalized() * 0.08
			for vertex: Vector3 in [a - side, a + side, b + side, a - side, b + side, b - side,
					a - side, b + side, a + side, a - side, b - side, b + side]:
				_path_mesh.surface_add_vertex(vertex)
		_path_mesh.surface_end()


func explode(pos: Vector3, data: Dictionary) -> void:
	var fire: bool = data.id == "fire"
	var radius := 3.0 if fire else 2.0
	Vfx.burst(self, pos, data.id)
	Game.sfx("boom" if fire else "ice", -9.0)
	for enemy: Enemy3D in get_tree().get_nodes_in_group("enemy"):
		if enemy.global_position.distance_to(pos) < radius:
			enemy.take_hit(data.id, data.damage, pos)
	for body: RigidBody3D in get_tree().get_nodes_in_group("movable"):
		var away := body.global_position - pos
		if away.length() < radius + 0.8:
			body.apply_impulse((away.normalized() + Vector3.UP * 0.5) * (6.0 if fire else 1.5))
	if fire:
		fort.blast(pos, 2.4, 7.0)


## Frappe le point visé, puis rebondit sur les ennemis proches.
func chain_lightning(from: Vector3, to: Vector3) -> void:
	Vfx.lightning(self, from, to)
	Vfx.burst(self, to, "bolt", 0.7)
	var data: Dictionary = Game.SPELLS[2]
	var struck := {}
	var pos := to
	for jump in 4:
		var next: Enemy3D
		var reach := 1.6 if jump == 0 else 7.0
		for enemy: Enemy3D in get_tree().get_nodes_in_group("enemy"):
			var distance := enemy.global_position.distance_to(pos)
			if distance < reach and not struck.has(enemy):
				next = enemy
				reach = distance
		if next == null:
			return
		struck[next] = true
		var center := next.global_position + Vector3.UP * 0.7
		if jump > 0:
			Vfx.lightning(self, pos, center)
			Vfx.burst(self, center, "bolt", 0.5)
		next.take_hit("bolt", data.damage, pos)
		pos = center


func add_shard(pos: Vector3) -> void:
	var area := Area3D.new()
	area.position = pos
	area.collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = 1.1
	var collision := CollisionShape3D.new()
	collision.shape = sphere
	area.add_child(collision)
	var gem := Node3D.new()
	area.add_child(gem)
	Sculpt.node(gem, Sculpt.crystal(0.2, 0.9), Sculpt.crystal_material(Color(1, 0.66, 0.16), 2.2))
	for i in 3:
		var a := TAU * i / 3.0
		Sculpt.node(gem, Sculpt.crystal(0.06, 0.3), Sculpt.crystal_material(Color(1, 0.66, 0.16), 2.2), Vector3(cos(a), 0, sin(a)) * 0.45, Vector3(0.3, a, 0))
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.8, 0.3)
	light.omni_range = 5.0
	area.add_child(light)
	add_child(area)
	var tween := gem.create_tween().set_loops()
	tween.tween_property(gem, "rotation:y", TAU, 3.0).from(0.0)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body == player:
			Vfx.burst(self, area.global_position, "shard")
			area.queue_free()
			Game.collect_shard("3d")
			if Game.shards["3d"] >= Game.SHARDS_NEEDED:
				open_portal.call_deferred())


func open_portal() -> void:
	if _portal:
		return
	Game.sfx("portal")
	_portal = Area3D.new()
	_portal.position = terrain.ground(0, -7) + Vector3.UP * 1.7
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 3.2, 0.8)
	var collision := CollisionShape3D.new()
	collision.shape = box
	_portal.add_child(collision)
	for i in 14:
		var a := TAU * i / 14.0
		var block := BoxMesh.new()
		block.size = Vector3(0.86, 0.55, 0.7) * randf_range(0.92, 1.08)
		Sculpt.node(_portal, block, Mats.pbr("stone", 0.7, Color.WHITE, true, true), Vector3(cos(a), sin(a), 0) * 1.85, Vector3(0, 0, a + PI / 2))
		Sculpt.node(_portal, Sculpt.crystal(0.05, 0.26), Sculpt.crystal_material(Color(0.6, 0.3, 1), 3.0), Vector3(cos(a + 0.22), sin(a + 0.22), 0.36) * 1.85 * Vector3(1, 1, 0.54), Vector3(0, 0, a))
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 3.4)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float s = sin(atan(p.y, p.x) * 3.0 + r * 9.0 - TIME * 4.0) * 0.5 + 0.5;
	ALBEDO = mix(vec3(0.05, 0.01, 0.2), vec3(1.1, 0.55, 2.2), pow(s, 2.0) * (1.1 - r * 0.6)) + vec3(1.6, 1.1, 2.4) * smoothstep(0.35, 0.0, r);
	ALPHA = smoothstep(0.98, 0.85, r) * 0.95;
}"
	quad.material = material
	var disc := MeshInstance3D.new()
	disc.mesh = quad
	_portal.add_child(disc)
	var light := OmniLight3D.new()
	light.light_color = Color(0.65, 0.4, 1)
	light.light_energy = 3.0
	light.omni_range = 9.0
	_portal.add_child(light)
	add_child(_portal)
	_portal.scale = Vector3.ONE * 0.05
	_portal.create_tween().tween_property(_portal, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_portal.body_entered.connect(func(body: Node3D) -> void:
		if body == player:
			portal_entered.emit.call_deferred())


func _on_player_died() -> void:
	if is_inside_tree():
		player.respawn.call_deferred()


## Appelé une fois de retour dans ce monde.
func resume() -> void:
	player.camera.make_current()
