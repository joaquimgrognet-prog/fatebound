extends SceneTree
## Joue une partie complète avec de vraies touches :
## godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd

var failures := 0
var game: Node
var main: Node


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func press(action: String, frames := 3) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputMap.action_get_events(action)[0].duplicate()
		event.pressed = down
		Input.parse_input_event(event)
		await wait(frames)


func check(ok: bool, label: String) -> void:
	print(("OK    " if ok else "FAIL  ") + label)
	if not ok:
		failures += 1


func face(target: Vector3) -> void:
	var to: Vector3 = target - main.island.player.global_position
	main.island.player.yaw = atan2(-to.x, -to.z)


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await wait(30)
	game = root.get_node("Game")
	main = current_scene
	var island = main.island
	var hero = island.player

	check(hero.is_on_floor(), "le mage est posé au sol")
	check(island.region.navigation_mesh.get_polygon_count() > 50, "navmesh calculé")
	var y: float = hero.position.y
	await press("jump", 10)
	check(hero.position.y > y + 0.5, "saut")
	await wait(60)

	# Marche tout droit dans les caisses.
	hero.position = island.terrain.ground(-1, -1) + Vector3.UP * 0.2
	await press("forward", 45)
	check(game.tested.has("push"), "caisses poussées")

	# IA : un ennemi vient jusqu'au joueur et le blesse.
	for enemy in get_nodes_in_group("enemy"):
		enemy.free()
	hero.position = hero.spawn
	var hunter = island.spawn_enemy(true)
	for i in 1500:
		await physics_frame
		if game.hp < 100:
			break
	check(game.hp < 100, "l'ennemi trouve le joueur et attaque")

	# Glace puis foudre.
	await press("spell_2")
	hunter.global_position = island.terrain.ground(0, -3) + Vector3.UP * 0.3
	face(hunter.global_position)
	await press("cast", 15)
	check(is_instance_valid(hunter) and hunter.slow_time > 0.0, "la glace ralentit")
	await press("spell_3")
	for i in 4:
		if is_instance_valid(hunter):
			face(hunter.global_position)
			await press("cast", 22)
	check(not is_instance_valid(hunter) and game.tested.has("kill"), "la foudre achève l'ennemi")

	# Fort.
	var closed: int = island.fort._blocks.size()
	hero.position = island.terrain.ground(17, 3) + Vector3.UP * 0.2
	face(island.fort.global_position)
	await press("spell_1")
	for i in 6:
		await press("cast", 18)
	check(island.fort._blocks.size() < closed * 0.93, "le feu détruit le fort (%d -> %d)" % [closed, island.fort._blocks.size()])
	await wait(90)
	var map: RID = island.get_world_3d().navigation_map
	var inside: Vector3 = island.fort.global_position
	check(NavigationServer3D.map_get_closest_point(map, inside).distance_to(inside) < 1.5, "navmesh recalculé dans le fort")

	hero.position = island.village + Vector3.UP * 0.5
	await wait(5)
	await press("night")
	await press("paths")
	await press("horde")
	check(get_nodes_in_group("enemy").size() >= 10, "horde")
	await wait(120)
	check(get_nodes_in_group("enemy").all(func(e): return e.global_position.y > -1.0), "personne ne tombe sous l'île")
	for enemy in get_nodes_in_group("enemy"):
		enemy.free()

	# Éclats, portail, crypte.
	for spot: Vector2 in [Vector2(17, 18), Vector2(17, -7), Vector2(-13, -17)]:
		hero.position = island.terrain.ground(spot.x, spot.y) + Vector3.UP * 0.3
		await wait(20)
	check(game.shards["3d"] == 3, "3 éclats sur l'île")
	await press("cast")  # sort en vol pendant le changement de monde
	await wait(70)
	for crate in get_nodes_in_group("crate"):
		crate.free()  # poussées au hasard, elles peuvent barrer le portail
	hero.position = island.terrain.ground(0, -5) + Vector3.UP * 0.2
	hero.yaw = 0.0
	await press("forward", 30)
	check(main.world == main.crypt, "le portail mène à la crypte")

	var crypt = main.crypt
	var mage = crypt.player
	var reachable := true
	for y2 in crypt.MAP.size():
		for x in crypt.MAP[y2].length():
			if crypt.MAP[y2][x] in ["S", "X", "e"]:
				var cell := Vector2i(x, y2)
				reachable = reachable and crypt.grid.get_id_path(crypt.cell_at(mage.position), cell).size() > 0
	check(reachable, "éclats et sortie de la crypte accessibles")
	var start: Vector2 = mage.position
	await press("right", 20)
	check(mage.position.x > start.x + 30, "déplacement 2D")
	await press("spell_1")
	var foe = get_first_node_in_group("enemy_2d")
	foe.position = mage.position + Vector2(100, 0)
	for i in 4:
		await press("cast", 18)
	check(not is_instance_valid(foe), "combat 2D")
	await press("swap_world")
	check(main.world == main.island, "Tab : retour sur l'île")
	await press("swap_world")
	for cell: Vector2i in [Vector2i(23, 1), Vector2i(1, 13), Vector2i(23, 13)]:
		for e in get_nodes_in_group("enemy_2d"):
			e.free()
		mage.position = crypt.cell_center(cell)
		await wait(15)
	check(game.shards["2d"] == 3, "3 éclats dans la crypte")
	mage.position = crypt.cell_center(Vector2i(15, 8))
	await wait(15)
	check(main.world == main.island, "la sortie ramène sur l'île")
	for id: String in game.FEATURES:
		check(game.tested.has(id), "case cochée : " + game.FEATURES[id])
	await wait(180)

	game.hurt_player(100)
	await wait(5)
	check(game.hp == 100 and island.player.position.distance_to(island.player.spawn) < 1.0, "mort puis réapparition")
	await press("restart", 20)
	check(game.score == 0 and game.tested.is_empty() and main.world == main.island, "R : nouvelle partie")
	print("RESULTAT : %d échec(s)" % failures)
	quit(1 if failures else 0)
