extends CharacterBody3D
## Déplacement (flèches) et saut (Espace).

@export var speed := 6.0
@export var jump_velocity := 5.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("ui_accept"):
		velocity.y = jump_velocity

	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity.x = direction.x * speed
	velocity.z = direction.y * speed
	move_and_slide()
