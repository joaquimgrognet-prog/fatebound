class_name World2DScene
extends Node2D
## La crypte : labyrinthe vu de dessus, ombres dynamiques et ennemis en A*.

signal exit_entered

const TILE := 64
const MAP: Array[String] = [
	"#########################",
	"#@....#.......#........S#",
	"#.....#.###.#.#.##.####.#",
	"#..#..#.#...#...#...#...#",
	"##.####.#.#######.#.#.#.#",
	"#.......#....e....#...#.#",
	"#.###.#####.###.#####.#.#",
	"#...#.....#.#.....#...#.#",
	"###.#####.#.#..X..#.###.#",
	"#...#...#...#.....#.....#",
	"#.###.#.###.###.###.###.#",
	"#...e.#...............#.#",
	"#.#######.#####.###.#.#.#",
	"#S....#...#...#..e..#..S#",
	"#########################",
]

var player := Player2D.new()
var grid := AStarGrid2D.new()

var _exit_pos := Vector2.ZERO
var _exit: Area2D
var _time := 0.0
var _enemy_spots: Array[Vector2] = []


func _ready() -> void:
	var dark := CanvasModulate.new()
	dark.color = Color(0.3, 0.29, 0.42)
	add_child(dark)
	grid.region = Rect2i(0, 0, MAP[0].length(), MAP.size())
	grid.cell_size = Vector2(TILE, TILE)
	grid.offset = Vector2(TILE, TILE) / 2.0
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()

	var occluder := OccluderPolygon2D.new()
	occluder.polygon = PackedVector2Array([Vector2(-32, -32), Vector2(32, -32), Vector2(32, 32), Vector2(-32, 32)])
	# La lumière entre dans la face visible du mur mais ne le traverse pas.
	occluder.cull_mode = OccluderPolygon2D.CULL_CLOCKWISE
	var wall_shape := RectangleShape2D.new()
	wall_shape.size = Vector2(TILE, TILE)
	for y in MAP.size():
		for x in MAP[y].length():
			var pos := cell_center(Vector2i(x, y))
			match MAP[y][x]:
				"#":
					grid.set_point_solid(Vector2i(x, y))
					var wall := StaticBody2D.new()
					wall.position = pos
					var collision := CollisionShape2D.new()
					collision.shape = wall_shape
					wall.add_child(collision)
					var shade := LightOccluder2D.new()
					shade.occluder = occluder
					wall.add_child(shade)
					add_child(wall)
				"@":
					player.spawn = pos + Vector2(32, 32)
				"S":
					_add_shard(pos)
				"X":
					_exit_pos = pos
				"e":
					_enemy_spots.append(pos)
	for spot in _enemy_spots:
		spawn_enemy(spot)
	for cell: Vector2i in [Vector2i(9, 3), Vector2i(15, 7), Vector2i(3, 9), Vector2i(20, 11), Vector2i(19, 1), Vector2i(12, 11)]:
		var torch := make_light(Color(1, 0.55, 0.25), 1.1, 3.2)
		torch.position = cell_center(cell)
		add_child(torch)
	player.position = player.spawn
	add_child(player)
	Game.player_died.connect(func() -> void:
		if is_inside_tree():
			player.position = player.spawn)


static func make_light(color: Color, energy: float, tiles: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = Vfx.soft_dot()
	light.texture_scale = tiles * TILE * 2.0 / 64.0
	light.color = color
	light.energy = energy
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	light.shadow_filter_smooth = 2.0
	return light


func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE


func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor()).clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)


func path_between(from: Vector2, to: Vector2) -> PackedVector2Array:
	return grid.get_point_path(cell_at(from), cell_at(to), true)


func spawn_enemy(pos: Vector2) -> void:
	var enemy := Enemy2D.new()
	enemy.position = pos
	enemy.world = self
	add_child(enemy)


func _process(delta: float) -> void:
	_time += delta
	if Input.is_action_just_pressed("horde"):
		Game.mark("horde")
		Game.message.emit("Une horde approche !")
		for spot in _enemy_spots:
			for i in 2:
				spawn_enemy(spot + Vector2(randf_range(-14, 14), randf_range(-14, 14)))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-2000, -2000, 6000, 5000), Color(0.09, 0.08, 0.14))
	for y in MAP.size():
		for x in MAP[y].length():
			var rect := Rect2(x * TILE, y * TILE, TILE, TILE)
			if MAP[y][x] == "#":
				draw_rect(rect, Color(0.3, 0.26, 0.42))
				draw_rect(Rect2(rect.position, Vector2(TILE, TILE - 14)), Color(0.5, 0.45, 0.68))
				var shift := 0 if y % 2 == 0 else 20
				draw_line(rect.position + Vector2(0, 25), rect.position + Vector2(TILE, 25), Color(0.38, 0.33, 0.52), 3)
				draw_line(rect.position + Vector2(20 + shift, 0), rect.position + Vector2(20 + shift, 25), Color(0.38, 0.33, 0.52), 3)
			else:
				var tone := 0.5 + 0.05 * ((x * 5 + y * 3) % 4)
				draw_rect(rect, Color(0.62, 0.58, 0.7) * tone)
				draw_rect(rect.grow(-1), Color(0.75, 0.7, 0.85) * tone)
	if _exit:
		for i in 4:
			var radius := 38.0 - i * 9.0
			draw_arc(_exit_pos, radius, _time * (3 + i), _time * (3 + i) + 4.6, 24, Color(0.75, 0.5, 1), 5)
	else:
		draw_arc(_exit_pos, 36, 0, TAU, 32, Color(0.4, 0.32, 0.55), 4)
	if Game.show_paths:
		for enemy: Enemy2D in get_tree().get_nodes_in_group("enemy_2d"):
			if enemy.path.size() > 1:
				draw_polyline(enemy.path, Color(1, 0.3, 0.25, 0.9), 5)


func _add_shard(pos: Vector2) -> void:
	var area := Area2D.new()
	area.position = pos
	var circle := CircleShape2D.new()
	circle.radius = 24
	var collision := CollisionShape2D.new()
	collision.shape = circle
	area.add_child(collision)
	var gem := Polygon2D.new()
	gem.polygon = PackedVector2Array([Vector2(0, -20), Vector2(12, 0), Vector2(0, 20), Vector2(-12, 0)])
	gem.color = Color(1, 0.85, 0.35)
	area.add_child(gem)
	area.add_child(make_light(Color(1, 0.8, 0.3), 1.2, 2.0))
	add_child(area)
	gem.create_tween().set_loops().tween_property(gem, "rotation", TAU, 3.0).from(0.0)
	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player:
			burst(area.position, Color(1, 0.85, 0.35))
			area.queue_free()
			Game.collect_shard("2d")
			if Game.shards["2d"] >= Game.SHARDS_NEEDED:
				_open_exit.call_deferred())


func _open_exit() -> void:
	Game.sfx("portal")
	_exit = Area2D.new()
	_exit.position = _exit_pos
	var circle := CircleShape2D.new()
	circle.radius = 28
	var collision := CollisionShape2D.new()
	collision.shape = circle
	_exit.add_child(collision)
	_exit.add_child(make_light(Color(0.7, 0.45, 1), 2.0, 4.0))
	add_child(_exit)
	_exit.body_entered.connect(func(body: Node2D) -> void:
		if body == player:
			exit_entered.emit.call_deferred())


func burst(pos: Vector2, color: Color, amount := 36, speed := 260.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.95
	p.spread = 180
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.2
	p.initial_velocity_max = speed
	p.damping_min = speed
	p.damping_max = speed * 1.5
	p.texture = Vfx.soft_dot()
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.6
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([color.lightened(0.6), Color(color, 0)])
	p.color_ramp = gradient
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	p.material = material
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	var light := make_light(color, 2.0, 3.0)
	light.position = pos
	add_child(light)
	var tween := light.create_tween()
	tween.tween_property(light, "energy", 0.0, 0.4)
	tween.tween_callback(light.queue_free)


func explode(pos: Vector2, data: Dictionary) -> void:
	burst(pos, data.color, 46 if data.id == "fire" else 30, 340.0 if data.id == "fire" else 240.0)
	Game.sfx("boom" if data.id == "fire" else data.id, -10.0)
	var radius := 95.0 if data.id == "fire" else 50.0
	for enemy: Enemy2D in get_tree().get_nodes_in_group("enemy_2d"):
		if enemy.position.distance_to(pos) < radius:
			enemy.take_hit(data, pos)


## Appelé une fois de retour dans ce monde.
func resume() -> void:
	player.camera.make_current()
	player.camera.reset_smoothing()
