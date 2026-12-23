extends Node
## Relie les deux mondes et l'interface. L'état d'un monde quitté est conservé.

var island: World3DScene
var crypt: World2DScene
var world: Node
var hud := Hud.new()
var music := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(hud)
	var theme: AudioStreamOggVorbis = load("res://assets/audio/theme.ogg")
	theme.loop = true
	music.stream = theme
	music.volume_db = -14.0
	add_child(music)
	music.play()
	_start()


func _start() -> void:
	Game.reset()
	for old: Node in [island, crypt]:
		if old:
			old.free()
	world = null
	island = World3DScene.new()
	crypt = World2DScene.new()
	island.portal_entered.connect(_go_to.bind(true))
	crypt.exit_entered.connect(_win)
	_go_to(false)
	Game.message.emit("Trouve les 3 éclats du destin")


func _go_to(to_crypt: bool) -> void:
	var next: Node = crypt if to_crypt else island
	if next == world:
		return
	if world:
		remove_child(world)
	world = next
	var first := not world.is_node_ready()
	if not first:
		# Avant l'ajout, sinon le mage réapparaît dans le portail et repart aussitôt.
		world.player.position = world.player.spawn
		world.player.velocity *= 0.0
	add_child(world)
	if not first:
		world.resume()
	hud.crosshair.visible = not to_crypt
	if to_crypt:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Game.mark("world2d")
		Game.message.emit("La crypte")
	Game.sfx("portal", -14.0)


func _win() -> void:
	Game.won = true
	Game.mark("win")
	_go_to(false)
	Game.message.emit("Quête accomplie !\nScore : %d" % Game.score)
	for i in 6:
		await get_tree().create_timer(0.35).timeout
		if world != island:
			break
		var offset := Vector3(randf_range(-5, 5), randf_range(3, 6), randf_range(-9, -4))
		Vfx.burst(island, island.player.global_position + offset, ["fire", "ice", "bolt", "shard"][i % 4], 1.2)
	Game.won = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("swap_world"):
		_go_to(world == island)
	elif event.is_action_pressed("paths"):
		Game.show_paths = not Game.show_paths
		Game.mark("paths")
	elif event.is_action_pressed("help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("quality"):
		Game.quality = (Game.quality + 1) % 3
		if world == island:
			island.apply_quality(Game.quality)
		Game.message.emit("Qualité : " + ["légère", "élevée", "cinéma"][Game.quality])
	elif event.is_action_pressed("restart"):
		_start.call_deferred()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and world == island:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	for other: Node in [island, crypt]:
		if is_instance_valid(other) and not other.is_inside_tree():
			other.free()
