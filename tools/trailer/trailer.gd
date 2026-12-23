extends SceneTree
## -- <plan> [image fixe]
const FPS := 24
const BAR := 2.4
var m; var isl; var T; var hero; var game
var cam := Camera3D.new()
var cap := Label.new(); var sub := Label.new(); var layer := CanvasLayer.new()
var shot := 0; var still := -1

func lab(l: Label, size: int, y: float, color: Color):
	l.add_theme_font_override("font", load("res://assets/fonts/cinzel-latin-700-normal.woff2"))
	l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0,0,0,0.7)); l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.position = Vector2(0,y); l.size = Vector2(1280, size*1.4); l.modulate.a = 0
	layer.add_child(l)

func key(a, down: bool):
	if down: Input.action_press(a)
	else: Input.action_release(a)

func aim(p: Vector3):
	var d = p - hero.global_position
	hero.yaw = atan2(-d.x,-d.z)

func lk(a: Vector3, b: Vector3): cam.look_at_from_position(a, b)

func _initialize():
	var args = OS.get_cmdline_user_args()
	shot = int(args[0]); if args.size() > 1: still = int(args[1])
	seed(11 + shot)
	game = root.get_node("Game")
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame; await process_frame
	m = current_scene; isl = m.island; T = isl.terrain; hero = isl.player
	m.music.stop(); m.hud.visible = false; m.hud.help.visible = false; game.won = true
	layer.layer = 50; root.add_child(layer)
	lab(cap, 46, 585, Color(1,0.93,0.8)); lab(sub, 20, 645, Color(1,1,1,0.85))
	isl.add_child(cam); cam.fov = 45; cam.make_current()
	var bars = {1:2,2:2,3:2,4:2,5:2,6:2,7:1,8:2,9:0}[shot]
	var frames := int(round((bars * BAR if bars else 4.0) * FPS))
	if still >= 0: RenderingServer.render_loop_enabled = false
	call("setup%d" % shot)
	for i in (8 if shot == 5 else 3): await process_frame
	print("START ", Engine.get_frames_drawn())
	for f in frames:
		var k = f / float(frames - 1)
		var t = f / float(FPS)
		var a = clampf(min((t-0.25)/0.4, (frames/float(FPS)-t-0.1)/0.35), 0, 1)
		cap.modulate.a = a; sub.modulate.a = a * 0.9
		call("shot%d" % shot, k, t, f)
		if f == still - 2: RenderingServer.render_loop_enabled = true
		await process_frame
		if f == still:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/claude-0/s/345595177370/scratchpad/t%d.png" % shot)
			print("STILL ", shot, " ", Time.get_ticks_msec(), "ms total")
			break
	print("END ", Engine.get_frames_drawn())
	for a in ["cast","forward","back","left","right","jump"]: Input.action_release(a)
	quit()

func ease_k(k): return k*k*(3-2*k)

func setup1(): cap.text = "Une île oubliée"
func shot1(k, _t, _f):
	var a = lerpf(-0.5, 0.15, ease_k(k)); var r = lerpf(66, 48, k)
	lk(Vector3(sin(a)*r, lerpf(5,17,ease_k(k)), cos(a)*r), Vector3(0, 4, 0))

func setup2():
	hero.position = T.ground(2.6, 0.2) + Vector3.UP*0.1; hero._model.rotation.y = 2.1
	cap.text = "Un mage lié au destin"
func shot2(k, _t, _f):
	var a = 2.1 + lerpf(0.75, -0.1, ease_k(k)); var r = lerpf(3.4, 1.9, ease_k(k))
	var p = hero.global_position
	cam.fov = 38
	hero._model.rotation.y = 2.1
	lk(p + Vector3(sin(a)*r, lerpf(0.9,1.6,k), cos(a)*r), p + Vector3(0, lerpf(1.15,1.5,k), 0))

func setup3():
	hero.position = T.ground(-1.2, 3.2) + Vector3.UP*0.1; game.select_spell(0); aim(T.ground(-0.6,-3.5))
	cap.text = "Feu, glace, foudre"; sub.text = "Physique Jolt · particules · lumière dynamique"
func shot3(k, t, f):
	aim(T.ground(-0.7,-3.5))
	key("cast", f in [14,15, 40,41, 62,63, 84,85])
	if f == 50: game.select_spell(1)
	if f == 74: game.select_spell(2)
	lk(T.ground(4.6 - k*1.2, 2.6 - k*0.8) + Vector3(0,1.5 + k*0.6,0), T.ground(-0.6,-2.0) + Vector3(0,1.5,0))

func setup4():
	hero.position = T.ground(17.6, 1.2) + Vector3.UP*0.1; game.select_spell(0); aim(isl.fort.global_position)
	cap.text = "Un monde qui s'effondre"; sub.text = "Fort destructible bloc par bloc"
func shot4(k, _t, f):
	aim(isl.fort.global_position + Vector3(sin(f*0.09)*2.8,0,0)); hero.pitch = 0.05
	key("cast", f > 12 and f < 98)
	lk(T.ground(23.4 - k*0.8, -0.4 - k*0.6) + Vector3(0,1.7 + k*0.9,0), isl.fort.global_position + Vector3(-0.5,1.9,0.8))

func setup5():
	isl._blend_night(0.75); game.show_paths = true; game.select_spell(2)
	hero.position = T.ground(-0.5, 3.5) + Vector3.UP*0.1
	for e in get_nodes_in_group("enemy"): e.free()
	for i in 9:
		var a = -PI/2 + (i-4)*0.24
		isl.spawn_enemy(true, T.ground(cos(a)*(9.5+i%3)*0.75, sin(a)*(8.0+(i%3)*1.7)))
	for c in get_nodes_in_group("crate"): c.free()
	cap.text = "Ils te traqueront"; sub.text = "Ennemis à recherche de chemin, tracée en rouge"
func shot5(k, _t, f):
	aim(T.ground(0,-6))
	if f == 60: game.show_paths = false
	key("cast", f in [30,31,52,53,70,71,88,89,104,105])
	key("back", f > 60 and f < 84)
	var p = hero.global_position
	lk(p + Vector3(1.5 - k*0.5, 1.9, 3.7), p + Vector3(-0.35,1.35,-3))

func setup6():
	cap.text = "Un village vivant"; sub.text = "Foule autonome · cycle jour / nuit"
	hero.position = T.ground(0,4)
func shot6(k, _t, _f):
	isl._blend_night(ease_k(clampf((k-0.2)/0.6,0,1)))
	var v = isl.village; var a = lerpf(0.5, 1.3, k)
	lk(v + Vector3(cos(a)*7.2, lerpf(2.9,1.8,k), sin(a)*7.2), v + Vector3(0,1.4,0) - Vector3(cos(a),0,sin(a))*3)

func setup7():
	isl._blend_night(1.0)
	for c in get_nodes_in_group("crate"): c.free()
	for e in get_nodes_in_group("enemy"): e.free()
	hero.position = T.ground(0,0.6) + Vector3.UP*0.1; hero.yaw = 0
	isl.open_portal(); 
	cap.text = "Franchis le portail"
func shot7(k, _t, f):
	key("forward", f > 30)
	lk(T.ground(1.9 - k*1.2, 4.2 - k*2.6) + Vector3(0,1.6,0), T.ground(0,-7) + Vector3(0,1.8,0))

func setup8():
	m._go_to(true); m.hud.visible = true; m.hud.show_message("", 0.0); game.show_paths = false
	var c = m.crypt
	c.player.position = c.cell_center(Vector2i(12, 7)); c.player.camera.reset_smoothing()
	for i in 5: c.spawn_enemy(c.cell_center(Vector2i(12 + i, 9 + i % 2)))
	c.spawn_enemy(c.cell_center(Vector2i(12, 11)))
	game.select_spell(0)
	cap.text = "De la 3D… à la 2D"; sub.text = ""
	cap.position.y = 30
func shot8(_k, _t, f):
	key("cast", f > 8)
	if f == 40: game.select_spell(1)
	if f == 66: game.select_spell(2)
	if f == 88: game.select_spell(0)
	key("down" if false else "back", f > 4 and f < 30); key("right", f > 24 and f < 80)

func setup9():
	isl._blend_night(0.0)
	cap.add_theme_font_size_override("font_size", 118); cap.size.y = 160; cap.position.y = 235; cap.text = "FATEBOUND"
	cap.add_theme_color_override("font_color", Color(1,0.84,0.5))
	sub.position.y = 395; sub.add_theme_font_size_override("font_size", 24); sub.text = "Prototype jouable · Godot 4 · images tirées du jeu"
func shot9(k, _t, _f):
	var a = lerpf(2.35, 2.5, k)
	lk(Vector3(sin(a)*56, 3.2, cos(a)*56), Vector3(0, 8.5, 0))
