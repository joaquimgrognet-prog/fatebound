class_name Spell3D
extends Area3D
## Projectile de feu ou de glace, qui explose au contact.

const SPEED := 24.0

var data: Dictionary
var direction := Vector3.FORWARD
var _life := 1.8
var _done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	collision.shape = sphere
	add_child(collision)
	if data.id == "ice":
		var shard := Sculpt.node(self, Sculpt.crystal(0.09, 0.8), Sculpt.crystal_material(data.color, 2.5))
		shard.quaternion = Quaternion(Vector3.UP, direction)
	else:
		Walker.part(self, Walker.ball_mesh(0.1), Vector3.ZERO, Color(1, 0.75, 0.35), 5.0)
	var tail := Vfx.trail(data.color)
	tail.amount = 70
	tail.lifetime = 0.4
	tail.scale_amount_max = 2.0
	add_child(tail)
	var light := OmniLight3D.new()
	light.light_color = data.color
	light.light_energy = 3.5
	light.omni_range = 5.0
	add_child(light)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * SPEED * delta
	_life -= delta
	if _life <= 0.0:
		_explode()


func _on_body_entered(body: Node3D) -> void:
	if not body is Player3D:
		_explode()


func _explode() -> void:
	if _done:
		return
	_done = true
	get_parent().explode.call_deferred(global_position, data)
	queue_free()
