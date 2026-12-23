class_name Player2D
extends CharacterBody2D
## Le mage vu de dessus : visée à la souris, ou automatique au clavier.

const SPEED := 260.0

var spawn := Vector2.ZERO
var camera := Camera2D.new()

var _facing := Vector2.RIGHT
var _cooldown := 0.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var circle := CircleShape2D.new()
	circle.radius = 18
	var collision := CollisionShape2D.new()
	collision.shape = circle
	add_child(collision)
	camera.zoom = Vector2(1.15, 1.15)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	add_child(camera)
	add_child(World2DScene.make_light(Color(0.85, 0.88, 1), 1.5, 5.5))


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("left", "right", "forward", "back")
	velocity = direction * SPEED
	move_and_slide()
	if direction.length() > 0.1:
		_facing = direction.normalized()
		Game.mark("move")
	_cooldown -= delta
	Game.read_spell_keys()
	if Input.is_action_pressed("cast") and _cooldown <= 0.0:
		_cast()
	queue_redraw()


func _cast() -> void:
	var data: Dictionary = Game.SPELLS[Game.spell]
	_cooldown = data.cooldown
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_facing = (get_global_mouse_position() - global_position).normalized()
	else:
		var best := 420.0
		for enemy: Node2D in get_tree().get_nodes_in_group("enemy_2d"):
			var query := PhysicsRayQueryParameters2D.create(global_position, enemy.global_position, 1, [get_rid()])
			var distance := global_position.distance_to(enemy.global_position)
			if distance < best and get_world_2d().direct_space_state.intersect_ray(query).is_empty():
				best = distance
				_facing = global_position.direction_to(enemy.global_position)
	if data.id != "ice":
		Game.mark(data.id)
	Game.sfx(data.id, -12.0)
	var shot := Spell2D.new()
	shot.data = data
	shot.direction = _facing
	shot.position = position + _facing * 16.0
	get_parent().add_child(shot)


func _draw() -> void:
	var robe := Color(0.3, 0.38, 0.9)
	draw_circle(Vector2(0, 5), 20, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, 18, robe)
	var staff := _facing.rotated(0.7) * 22.0
	draw_line(staff - _facing * 12.0, staff + _facing * 14.0, Color(0.55, 0.38, 0.25), 4)
	draw_circle(staff + _facing * 16.0, 7, Game.SPELLS[Game.spell].color)
	draw_circle(Vector2.ZERO, 14, robe.darkened(0.35))
	draw_circle(-_facing * 3.0, 8, robe.darkened(0.1))
	draw_circle(-_facing * 8.0, 4, robe.lightened(0.25))
