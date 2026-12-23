class_name Spell2D
extends Area2D
## Projectile 2D ; la foudre traverse les ennemis.

const SPEED := 620.0

var data: Dictionary
var direction := Vector2.RIGHT
var _life := 1.2
var _done := false


func _ready() -> void:
	collision_mask = 1 | 2
	var circle := CircleShape2D.new()
	circle.radius = 8
	var collision := CollisionShape2D.new()
	collision.shape = circle
	add_child(collision)
	add_child(World2DScene.make_light(data.color, 1.6, 2.5))
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += direction * SPEED * delta
	_life -= delta
	if _life <= 0.0:
		_explode()


func _on_body_entered(body: Node2D) -> void:
	if body is Player2D:
		return
	if data.id == "bolt" and body is Enemy2D:
		body.take_hit(data, position)
		get_parent().burst.call_deferred(position, data.color, 20)
		return
	_explode()


func _explode() -> void:
	if _done:
		return
	_done = true
	get_parent().explode.call_deferred(position, data)
	queue_free()


func _draw() -> void:
	for i in 5:
		draw_circle(-direction * i * 8.0, 10.0 - i * 1.7, Color(data.color, 0.9 - i * 0.17))
	draw_circle(Vector2.ZERO, 5, Color.WHITE)
