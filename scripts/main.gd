extends Node
## Bascule entre le monde 2D et le monde 3D avec Tab.

const WORLDS: Array[PackedScene] = [
	preload("res://scenes/world_2d.tscn"),
	preload("res://scenes/world_3d.tscn"),
]

var _index := 0
var _world: Node


func _ready() -> void:
	_load_world()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_TAB and event.pressed and not event.echo:
		_index = (_index + 1) % WORLDS.size()
		_load_world()


func _load_world() -> void:
	if _world:
		_world.queue_free()
	_world = WORLDS[_index].instantiate()
	add_child(_world)
