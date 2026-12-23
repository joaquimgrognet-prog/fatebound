class_name Hud
extends CanvasLayer
## Interface : vie, score, sorts, liste des fonctions testées et messages.

const TITLE_FONT := preload("res://assets/fonts/cinzel-latin-700-normal.woff2")
const GOLD := Color(1, 0.84, 0.45)
const HELP := "ZQSD / flèches : bouger     Espace : sauter     Souris ou A / E : caméra
Clic ou F : lancer le sort     1 2 3 : Feu, Glace, Foudre
Tab : 2D / 3D     H : horde     N : jour / nuit     P : chemins de l'IA
R : recommencer     Échap : libérer la souris     F1 : cacher l'aide     F2 : qualité graphique"

var crosshair := Label.new()
var help := Label.new()

var _bar := ProgressBar.new()
var _stats := Label.new()
var _spells: Array[Label] = []
var _checks := {}
var _check_title := Label.new()
var _message := Label.new()
var _tween: Tween


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_bar.show_percentage = false
	_bar.position = Vector2(24, 22)
	_bar.size = Vector2(260, 16)
	_bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.5)))
	_bar.add_theme_stylebox_override("fill", _box(Color(0.88, 0.25, 0.3)))
	root.add_child(_bar)
	_style(_stats, 19, Color.WHITE)
	_stats.position = Vector2(24, 44)
	root.add_child(_stats)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.offset_top = -66
	row.offset_bottom = -20
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.add_theme_constant_override("separation", 10)
	root.add_child(row)
	for i in Game.SPELLS.size():
		var label := Label.new()
		_style(label, 19, Color.WHITE)
		label.text = "%d  %s" % [i + 1, Game.SPELLS[i].name]
		label.custom_minimum_size = Vector2(120, 42)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		_spells.append(label)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -20
	panel.offset_top = 18
	var box := _box(Color(0.04, 0.05, 0.1, 0.62))
	box.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", box)
	root.add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	panel.add_child(list)
	_style(_check_title, 17, GOLD)
	list.add_child(_check_title)
	for id: String in Game.FEATURES:
		var label := Label.new()
		_style(label, 15, Color.WHITE)
		list.add_child(label)
		_checks[id] = label

	_style(help, 15, Color(1, 1, 1, 0.92))
	help.text = HELP
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_left = 24
	help.offset_bottom = -76
	root.add_child(help)

	_style(crosshair, 26, Color(1, 1, 1, 0.8))
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.grow_horizontal = Control.GROW_DIRECTION_BOTH
	crosshair.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(crosshair)

	_style(_message, 40, GOLD)
	_message.add_theme_font_override("font", TITLE_FONT)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.offset_top = 130
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate.a = 0.0
	root.add_child(_message)

	Game.changed.connect(refresh)
	Game.feature_tested.connect(func(_id: String) -> void: refresh())
	Game.message.connect(show_message)
	refresh()


func refresh() -> void:
	_bar.value = Game.hp
	_stats.text = "Score %d      Éclats : île %d/3, crypte %d/3" % [Game.score, Game.shards["3d"], Game.shards["2d"]]
	for i in _spells.size():
		var color: Color = Game.SPELLS[i].color
		var active := i == Game.spell
		var box := _box(Color(color, 0.75) if active else Color(0, 0, 0, 0.5))
		box.border_color = color
		box.set_border_width_all(2)
		_spells[i].add_theme_stylebox_override("normal", box)
	_check_title.text = "À tester  %d / %d" % [Game.tested.size(), Game.FEATURES.size()]
	for id: String in _checks:
		var done: bool = Game.tested.has(id)
		_checks[id].text = ("✓  " if done else "·   ") + Game.FEATURES[id]
		_checks[id].add_theme_color_override("font_color", Color(0.5, 1, 0.6) if done else Color(1, 1, 1, 0.8))


func show_message(text: String, seconds := 2.2) -> void:
	_message.text = text
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_message, "modulate:a", 1.0, 0.2)
	_tween.tween_interval(seconds)
	_tween.tween_property(_message, "modulate:a", 0.0, 0.6)


func _style(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("outline_size", 5)


func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(7)
	return box
