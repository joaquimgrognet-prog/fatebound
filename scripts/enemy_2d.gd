class_name Enemy2D
extends CharacterBody2D
## Ombre de la crypte : cherche le joueur avec A* sur la grille.

const SIGHT := 520.0

var world: World2DScene
var hp := 60
var path := PackedVector2Array()

var _speed := randf_range(95, 135)
var _slow := 0.0
var _repath := 0.0
var _attack := 0.0
var _push := Vector2.ZERO
var _hunting := false
var _time := randf() * 9.0


func _ready() -> void:
	add_to_group("enemy_2d")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1 | 2
	var circle := CircleShape2D.new()
	circle.radius = 17
	var collision := CollisionShape2D.new()
	collision.shape = circle
	add_child(collision)
	add_child(World2DScene.make_light(Color(1, 0.2, 0.25), 0.7, 1.4))


func _physics_process(delta: float) -> void:
	_time += delta
	_slow = maxf(_slow - delta, 0.0)
	_attack -= delta
	_repath -= delta
	var target := world.player.position
	if _repath <= 0.0:
		_repath = 0.3
		_hunting = _hunting or position.distance_to(target) < SIGHT
		path = world.path_between(position, target) if _hunting else PackedVector2Array()
	while path.size() > 0 and position.distance_to(path[0]) < 14.0:
		path.remove_at(0)
	# Le premier point est la case actuelle : on l'ignore pour ne pas reculer.
	var next := target if path.size() < 2 else path[1]
	if path.size() >= 2 and position.distance_to(path[0]) > 26.0:
		next = path[0]
	var direction := position.direction_to(next) if _hunting else Vector2.ZERO
	velocity = direction * _speed * (0.25 if _slow > 0.0 else 1.0) + _push
	_push = _push.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	if _attack <= 0.0 and position.distance_to(target) < 42.0:
		_attack = 1.0
		Game.hurt_player(10)
	queue_redraw()


func take_hit(data: Dictionary, from: Vector2) -> void:
	if hp <= 0:
		return
	hp -= data.damage
	_hunting = true
	_push = from.direction_to(position) * 220.0
	if data.id == "ice":
		_slow = 4.0
		Game.mark("ice")
	if hp <= 0:
		world.burst.call_deferred(position, Color(0.7, 0.3, 1))
		Game.enemy_killed()
		queue_free()


func _draw() -> void:
	var color := Color(0.35, 0.7, 1) if _slow > 0.0 else Color(0.42, 0.18, 0.55)
	for i in 8:
		var angle := TAU * i / 8.0 + _time
		draw_circle(Vector2.from_angle(angle) * (15 + sin(_time * 6 + i) * 3), 7, color)
	draw_circle(Vector2.ZERO, 17, color.darkened(0.45))
	var look := position.direction_to(world.player.position)
	for side: float in [-0.45, 0.45]:
		draw_circle(look.rotated(side) * 10, 4, Color(1, 0.3, 0.2))
