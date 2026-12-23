extends Node
## État partagé (vie, éclats, sorts, fonctions testées), touches et sons.

signal changed
signal message(text: String)
signal feature_tested(id: String)
signal player_died

const MAX_HP := 100
const SHARDS_NEEDED := 3
const SPELLS: Array[Dictionary] = [
	{"id": "fire", "name": "Feu", "color": Color(1.0, 0.42, 0.1), "damage": 40, "cooldown": 0.45},
	{"id": "ice", "name": "Glace", "color": Color(0.4, 0.85, 1.0), "damage": 25, "cooldown": 0.35},
	{"id": "bolt", "name": "Foudre", "color": Color(0.75, 0.5, 1.0), "damage": 30, "cooldown": 0.6},
]
const FEATURES := {
	"move": "Se déplacer",
	"jump": "Sauter",
	"push": "Pousser une caisse",
	"fire": "Lancer Feu",
	"ice": "Geler un ennemi",
	"bolt": "Lancer Foudre",
	"break": "Détruire le fort",
	"kill": "Vaincre un ennemi",
	"crowd": "Visiter le village",
	"shard": "Trouver un éclat",
	"night": "Changer jour / nuit",
	"paths": "Voir les chemins (IA)",
	"horde": "Appeler une horde",
	"world2d": "Entrer dans la crypte 2D",
	"win": "Finir la quête",
}
## Touches physiques : WASD sur QWERTY = ZQSD sur AZERTY.
const KEYS := {
	"left": [KEY_A, KEY_LEFT],
	"right": [KEY_D, KEY_RIGHT],
	"forward": [KEY_W, KEY_UP],
	"back": [KEY_S, KEY_DOWN],
	"jump": [KEY_SPACE],
	"cast": [KEY_F],
	"spell_1": [KEY_1],
	"spell_2": [KEY_2],
	"spell_3": [KEY_3],
	"turn_left": [KEY_Q],
	"turn_right": [KEY_E],
	"swap_world": [KEY_TAB],
	"horde": [KEY_H],
	"night": [KEY_N],
	"paths": [KEY_P],
	"help": [KEY_F1],
	"quality": [KEY_F2],
	"restart": [KEY_R],
}

var hp := MAX_HP
var score := 0
var shards := {"3d": 0, "2d": 0}
var spell := 0
var show_paths := false
## Qualité graphique : 0 légère, 1 élevée, 2 cinéma.
var quality := 1
var won := false
var tested := {}

var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _sounds := {}


func _ready() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("cast", click)

	for id in ["fire", "boom", "ice", "bolt", "jump", "hurt", "pickup", "portal"]:
		_sounds[id] = load("res://assets/audio/%s.wav" % id)
	for i in 10:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func reset() -> void:
	hp = MAX_HP
	score = 0
	shards = {"3d": 0, "2d": 0}
	spell = 0
	won = false
	show_paths = false
	tested.clear()
	changed.emit()


func sfx(id: String, volume_db := -8.0) -> void:
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _sounds[id]
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.92, 1.08)
	player.play()


func mark(id: String) -> void:
	if tested.has(id):
		return
	tested[id] = true
	feature_tested.emit(id)


func select_spell(index: int) -> void:
	spell = index
	changed.emit()


## Lit les touches 1, 2, 3 ; commun aux deux joueurs.
func read_spell_keys() -> void:
	for i in SPELLS.size():
		if Input.is_action_just_pressed("spell_%d" % (i + 1)):
			select_spell(i)


func hurt_player(amount: int) -> void:
	if hp <= 0 or won:
		return
	hp = maxi(hp - amount, 0)
	sfx("hurt")
	changed.emit()
	if hp == 0:
		message.emit("Tu es tombé… retour au départ")
		player_died.emit()
		hp = MAX_HP
		changed.emit()


func enemy_killed() -> void:
	score += 100
	mark("kill")
	changed.emit()


func collect_shard(world: String) -> void:
	shards[world] += 1
	score += 250
	hp = mini(hp + 25, MAX_HP)
	sfx("pickup")
	mark("shard")
	changed.emit()
	if shards[world] >= SHARDS_NEEDED:
		message.emit("Le portail est ouvert !")
	else:
		message.emit("Éclat du destin %d / %d" % [shards[world], SHARDS_NEEDED])
