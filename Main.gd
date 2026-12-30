extends Spatial

var root_node: Spatial
var player: Spatial
var cam: Camera
var gun_holder: Spatial
var muzzle_flash: MeshInstance
var aim_marker: MeshInstance
var sun_light: DirectionalLight
var world_env: WorldEnvironment

var plots = []
var crows = []
var clouds = []
var hit_sparks = []

var game_state = "TITLE"
var yaw = 0.0
var pitch = 0.0
var move_vec = Vector2.ZERO
var joy_touch_idx = -1
var look_touch_idx = -1
var joy_center = Vector2(115, 365)
var joy_knob_pos = Vector2(115, 365)

var score = 0
var coins = 50
var crops_sold = 0
var farm_hp = 100
var max_farm_hp = 100
var wave_num = 1
var crows_killed_in_wave = 0
var crows_per_wave = 6

var selected_seed = 0
var grow_speed_mult = 1.0
var gun_damage = 1
var ammo = 6
var max_ammo = 6
var reload_timer = 0.0
var is_reloading = false
var shoot_cooldown = 0.0

var spawn_timer = 2.0
var gun_recoil = 0.0
var flash_timer = 0.0
var day_time = 0.15

var hud_layer: CanvasLayer
var title_layer: CanvasLayer
var pause_layer: CanvasLayer

var lbl_status: Label
var lbl_wave: Label
var lbl_ammo: Label
var lbl_hint: Label
var lbl_action: Label
var lbl_seed: Label
var lbl_upgrade: Label
var joy_knob_rect: ColorRect

var rect_shoot = Rect2(705, 325, 130, 80)
var rect_action = Rect2(705, 235, 130, 75)
var rect_reload = Rect2(575, 340, 115, 65)
var rect_seed = Rect2(675, 15, 160, 44)
var rect_upgrade = Rect2(675, 68, 160, 44)

var sfx_shoot: AudioStreamPlayer
var sfx_hit: AudioStreamPlayer
var sfx_plant: AudioStreamPlayer

var res_barn = load("res://assets/Barn.glb")
var res_fence = load("res://assets/Fence.glb")
var res_revolver = load("res://assets/Revolver.glb")
var res_crow = load("res://assets/Crow.glb")
var res_carrot = load("res://assets/Carrot.glb")
var res_tomato = load("res://assets/Tomato.glb")

func _ready():
	randomize()
	get_tree().set_auto_accept_quit(false)
	root_node = self
	_setup_audio()
	_setup_environment()
	_setup_world()
	_setup_scenery()
	_setup_player()
	_setup_hud()
	_setup_title_menu()
	_setup_pause_menu()
	_set_state("TITLE")

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST or what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST:
		if game_state == "PLAYING":
			_set_state("PAUSED")
		elif game_state == "PAUSED":
			_set_state("PLAYING")

func _set_state(new_state: String):
	game_state = new_state
	joy_touch_idx = -1
	look_touch_idx = -1
	move_vec = Vector2.ZERO
	joy_knob_pos = joy_center
	if title_layer:
		title_layer.visible = (game_state == "TITLE")
	if pause_layer:
		pause_layer.visible = (game_state == "PAUSED")
	if hud_layer:
		hud_layer.visible = (game_state == "PLAYING" or game_state == "GAMEOVER")

func _setup_audio():
	sfx_shoot = AudioStreamPlayer.new()
	sfx_shoot.stream = load("res://shoot.wav")
	sfx_shoot.volume_db = -2.0
	root_node.add_child(sfx_shoot)

	sfx_hit = AudioStreamPlayer.new()
	sfx_hit.stream = load("res://crow_hit.wav")
	sfx_hit.volume_db = 0.0
	root_node.add_child(sfx_hit)

	sfx_plant = AudioStreamPlayer.new()
	sfx_plant.stream = load("res://plant.wav")
	sfx_plant.volume_db = -3.0
	root_node.add_child(sfx_plant)

func _setup_environment():
	world_env = WorldEnvironment.new()
	var env = Environment.new()
	var sky = ProceduralSky.new()
	sky.sky_top_color = Color(0.18, 0.56, 0.95)
	sky.sky_horizon_color = Color(0.72, 0.89, 0.98)
	sky.ground_bottom_color = Color(0.20, 0.45, 0.18)
	sky.ground_horizon_color = Color(0.55, 0.78, 0.55)
	sky.sun_color = Color(1.0, 0.96, 0.82)
	sky.sun_latitude = 38.0
	sky.sun_longitude = 35.0
	env.background_mode = Environment.BG_SKY
	env.background_sky = sky
	env.ambient_light_color = Color(0.85, 0.88, 0.92)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_color = Color(0.72, 0.89, 0.98)
	env.fog_depth_begin = 32.0
	env.fog_depth_end = 90.0
	world_env.environment = env
	root_node.add_child(world_env)

	sun_light = DirectionalLight.new()
	sun_light.rotation_degrees = Vector3(-52, 35, 0)
	sun_light.light_color = Color(1.0, 0.97, 0.90)
	sun_light.light_energy = 1.15
	sun_light.shadow_enabled = false
	root_node.add_child(sun_light)

func _add_glb(packed, parent, pos, rot_deg = Vector3.ZERO, scl = Vector3.ONE):
	if not packed:
		return null
	var inst = packed.instance()
	inst.translation = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)
	return inst

func _find_first_mesh(node: Node) -> MeshInstance:
	if node is MeshInstance and node.mesh != null:
		return node as MeshInstance
	for child in node.get_children():
		var found = _find_first_mesh(child)
		if found != null:
			return found as MeshInstance
	return null

func _make_box_mesh(pos: Vector3, sz: Vector3, col: Color, rot_deg = Vector3.ZERO) -> MeshInstance:
	var mi = MeshInstance.new()
	var cm = CubeMesh.new()
	cm.size = sz
	mi.mesh = cm
	var mat = SpatialMaterial.new()
	mat.albedo_color = col
	mi.material_override = mat
	mi.translation = pos
	mi.rotation_degrees = rot_deg
	root_node.add_child(mi)
	return mi

func _setup_world():
	var ground = MeshInstance.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(180, 180)
	ground.mesh = pm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.28, 0.66, 0.24)
	ground.material_override = mat
	root_node.add_child(ground)

	var inner_yard = MeshInstance.new()
	var iy_pm = PlaneMesh.new()
	iy_pm.size = Vector2(30, 26)
	inner_yard.mesh = iy_pm
	var iy_mat = SpatialMaterial.new()
	iy_mat.albedo_color = Color(0.33, 0.71, 0.27)
	inner_yard.material_override = iy_mat
	inner_yard.translation = Vector3(0, 0.005, -0.5)
	root_node.add_child(inner_yard)

	var path_mesh = MeshInstance.new()
	var path_pm = PlaneMesh.new()
	path_pm.size = Vector2(3.6, 28.0)
	path_mesh.mesh = path_pm
	var path_mat = SpatialMaterial.new()
	path_mat.albedo_color = Color(0.66, 0.54, 0.36)
	path_mesh.material_override = path_mat
	path_mesh.translation = Vector3(0, 0.012, -3.5)
	root_node.add_child(path_mesh)

	var barn = _add_glb(res_barn, root_node, Vector3(0, 0, -19.5), Vector3(0, 0, 0), Vector3(1.0, 1.0, 1.0))
	if barn != null:
		var m_node = _find_first_mesh(barn)
		if m_node != null:
			var sz_y = m_node.mesh.get_aabb().size.y
			if sz_y > 0.0001:
				var fit = 7.5 / sz_y
				barn.scale = Vector3(fit, fit, fit)
			else:
				barn.scale = Vector3(6.0, 6.0, 6.0)
		else:
			barn.scale = Vector3(6.0, 6.0, 6.0)

	for i in range(-5, 6):
		if abs(i) > 0:
			_add_glb(res_fence, root_node, Vector3(i * 3.0, 0, -13.5), Vector3.ZERO, Vector3(1.15, 1.15, 1.15))
		_add_glb(res_fence, root_node, Vector3(i * 3.0, 0, 12.5), Vector3.ZERO, Vector3(1.15, 1.15, 1.15))

	for j in range(-4, 5):
		_add_glb(res_fence, root_node, Vector3(-15.5, 0, j * 3.0), Vector3(0, 90, 0), Vector3(1.15, 1.15, 1.15))
		_add_glb(res_fence, root_node, Vector3(15.5, 0, j * 3.0), Vector3(0, 90, 0), Vector3(1.15, 1.15, 1.15))

	var soil_mat = SpatialMaterial.new()
	soil_mat.albedo_color = Color(0.36, 0.22, 0.12)

	var rim_mat = SpatialMaterial.new()
	rim_mat.albedo_color = Color(0.26, 0.15, 0.08)

	for r in range(2):
		for c in range(3):
			var p_pos = Vector3((c - 1) * 4.2, 0.05, -3.2 - r * 3.8)
			if c == 1:
				p_pos.x = 3.2 if r == 0 else -3.2

			var rim = MeshInstance.new()
			var r_cm = CubeMesh.new()
			r_cm.size = Vector3(2.45, 0.08, 2.45)
			rim.mesh = r_cm
			rim.material_override = rim_mat
			rim.translation = p_pos - Vector3(0, 0.01, 0)
			root_node.add_child(rim)

			var box = MeshInstance.new()
			var cm = CubeMesh.new()
			cm.size = Vector3(2.2, 0.1, 2.2)
			box.mesh = cm
			box.material_override = soil_mat
			box.translation = p_pos
			root_node.add_child(box)

			plots.append({
				"pos": p_pos,
				"state": 0,
				"grow": 0.0,
				"type": 0,
				"node": null
			})

	aim_marker = MeshInstance.new()
	var am_mesh = CubeMesh.new()
	am_mesh.size = Vector3(2.35, 0.04, 2.35)
	aim_marker.mesh = am_mesh
	var am_mat = SpatialMaterial.new()
	am_mat.flags_unshaded = true
	am_mat.flags_transparent = true
	am_mat.albedo_color = Color(1.0, 0.92, 0.2, 0.45)
	aim_marker.material_override = am_mat
	aim_marker.visible = false
	root_node.add_child(aim_marker)
func _spawn_tree(pos: Vector3, scale_h: float):
	var trunk_h = 2.2 * scale_h
	_make_box_mesh(pos + Vector3(0, trunk_h * 0.5, 0), Vector3(0.55, trunk_h, 0.55), Color(0.42, 0.26, 0.14))
	_make_box_mesh(pos + Vector3(0, trunk_h + 1.1 * scale_h, 0), Vector3(2.8 * scale_h, 2.2 * scale_h, 2.8 * scale_h), Color(0.16, 0.52, 0.18))
	_make_box_mesh(pos + Vector3(0, trunk_h + 2.4 * scale_h, 0), Vector3(1.9 * scale_h, 1.5 * scale_h, 1.9 * scale_h), Color(0.22, 0.62, 0.22))

func _setup_scenery():
	var hill_cols = [
		Color(0.22, 0.56, 0.22),
		Color(0.26, 0.60, 0.24),
		Color(0.19, 0.49, 0.20)
	]
	for i in range(18):
		var ang = (float(i) / 18.0) * PI * 2.0
		var dist = rand_range(44.0, 58.0)
		var hx = cos(ang) * dist
		var hz = sin(ang) * dist
		var hw = rand_range(16.0, 26.0)
		var hh = rand_range(7.0, 15.0)
		_make_box_mesh(Vector3(hx, hh * 0.45, hz), Vector3(hw, hh, hw), hill_cols[i % 3], Vector3(0, rand_range(0, 45), 0))

	var tree_spots = [
		Vector3(-19, 0, -16), Vector3(19, 0, -16), Vector3(-21, 0, -5), Vector3(21, 0, -4),
		Vector3(-20, 0, 7), Vector3(20, 0, 8), Vector3(-14, 0, -23), Vector3(14, 0, -23),
		Vector3(-25, 0, -12), Vector3(25, 0, -11), Vector3(-18, 0, 16), Vector3(18, 0, 16),
		Vector3(-8, 0, 18), Vector3(9, 0, 18), Vector3(-26, 0, 2), Vector3(26, 0, 3)
	]
	for t_pos in tree_spots:
		_spawn_tree(t_pos, rand_range(0.85, 1.35))

	for b in range(14):
		var bx = rand_range(-24.0, 24.0)
		var bz = rand_range(-22.0, 16.0)
		if abs(bx) < 15.5 and abs(bz) < 13.5:
			continue
		_make_box_mesh(Vector3(bx, 0.45, bz), Vector3(1.4, 0.9, 1.3), Color(0.20, 0.58, 0.20))

	_make_box_mesh(Vector3(-9.5, 0.55, -10.5), Vector3(1.5, 1.1, 1.1), Color(0.88, 0.76, 0.25))
	_make_box_mesh(Vector3(-8.0, 0.45, -10.8), Vector3(1.2, 0.9, 1.0), Color(0.84, 0.72, 0.22))
	_make_box_mesh(Vector3(9.5, 0.55, -10.5), Vector3(1.4, 1.1, 1.2), Color(0.86, 0.74, 0.24))

	var cloud_mat = SpatialMaterial.new()
	cloud_mat.flags_unshaded = true
	cloud_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	for c in range(10):
		var c_node = Spatial.new()
		c_node.translation = Vector3(rand_range(-55.0, 55.0), rand_range(22.0, 30.0), rand_range(-55.0, 35.0))
		root_node.add_child(c_node)

		var main_puff = MeshInstance.new()
		var m_cm = CubeMesh.new()
		m_cm.size = Vector3(rand_range(8.0, 14.0), 1.8, rand_range(5.0, 8.0))
		main_puff.mesh = m_cm
		main_puff.material_override = cloud_mat
		c_node.add_child(main_puff)

		var top_puff = MeshInstance.new()
		var t_cm = CubeMesh.new()
		t_cm.size = Vector3(m_cm.size.x * 0.6, 1.5, m_cm.size.z * 0.7)
		top_puff.mesh = t_cm
		top_puff.material_override = cloud_mat
		top_puff.translation = Vector3(0.8, 1.2, 0)
		c_node.add_child(top_puff)

		clouds.append({"node": c_node, "speed": rand_range(0.6, 1.3)})

func _setup_player():
	player = Spatial.new()
	player.translation = Vector3(0, 1.65, 5.5)
	root_node.add_child(player)

	cam = Camera.new()
	cam.fov = 70.0
	cam.near = 0.1
	cam.far = 95.0
	cam.current = true
	player.add_child(cam)

	gun_holder = Spatial.new()
	gun_holder.translation = Vector3(0.22, -0.17, -0.45)
	cam.add_child(gun_holder)

	_add_glb(res_revolver, gun_holder, Vector3.ZERO, Vector3(0, 90, 0), Vector3(0.18, 0.18, 0.18))

	muzzle_flash = MeshInstance.new()
	var sm = SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	muzzle_flash.mesh = sm
	var fmat = SpatialMaterial.new()
	fmat.flags_unshaded = true
	fmat.albedo_color = Color(1.0, 0.85, 0.2)
	muzzle_flash.material_override = fmat
	muzzle_flash.translation = Vector3(-0.02, 0.05, -0.32)
	muzzle_flash.visible = false
	gun_holder.add_child(muzzle_flash)

func _make_touch_box(parent, r: Rect2, col: Color, txt: String) -> Label:
	var border = ColorRect.new()
	border.rect_position = r.position - Vector2(2, 2)
	border.rect_size = r.size + Vector2(4, 4)
	border.color = Color(1, 1, 1, 0.35)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(border)

	var panel = ColorRect.new()
	panel.rect_position = r.position
	panel.rect_size = r.size
	panel.color = col
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)

	var lbl = Label.new()
	lbl.text = txt
	lbl.rect_position = r.position
	lbl.rect_size = r.size
	lbl.align = Label.ALIGN_CENTER
	lbl.valign = Label.VALIGN_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl

func _setup_hud():
	hud_layer = CanvasLayer.new()
	root_node.add_child(hud_layer)

	var top_bar = ColorRect.new()
	top_bar.rect_position = Vector2(10, 8)
	top_bar.rect_size = Vector2(450, 62)
	top_bar.color = Color(0.08, 0.1, 0.14, 0.55)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(top_bar)

	lbl_status = Label.new()
	lbl_status.rect_position = Vector2(18, 12)
	lbl_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(lbl_status)

	lbl_wave = Label.new()
	lbl_wave.rect_position = Vector2(18, 32)
	lbl_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(lbl_wave)

	lbl_ammo = Label.new()
	lbl_ammo.rect_position = Vector2(18, 50)
	lbl_ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(lbl_ammo)

	lbl_hint = Label.new()
	lbl_hint.rect_position = Vector2(227, 442)
	lbl_hint.rect_size = Vector2(400, 26)
	lbl_hint.align = Label.ALIGN_CENTER
	lbl_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(lbl_hint)

	var cross_h = ColorRect.new()
	cross_h.rect_size = Vector2(14, 2)
	cross_h.rect_position = Vector2(420, 239)
	cross_h.color = Color(1, 1, 0.2, 0.95)
	cross_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(cross_h)

	var cross_v = ColorRect.new()
	cross_v.rect_size = Vector2(2, 14)
	cross_v.rect_position = Vector2(426, 233)
	cross_v.color = Color(1, 1, 0.2, 0.95)
	cross_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(cross_v)

	var joy_bg = ColorRect.new()
	joy_bg.rect_size = Vector2(116, 116)
	joy_bg.rect_position = joy_center - Vector2(58, 58)
	joy_bg.color = Color(1, 1, 1, 0.18)
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(joy_bg)

	joy_knob_rect = ColorRect.new()
	joy_knob_rect.rect_size = Vector2(40, 40)
	joy_knob_rect.rect_position = joy_center - Vector2(20, 20)
	joy_knob_rect.color = Color(1, 1, 1, 0.55)
	joy_knob_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(joy_knob_rect)

	_make_touch_box(hud_layer, rect_shoot, Color(0.85, 0.22, 0.2, 0.85), "TEMBAK")
	lbl_action = _make_touch_box(hud_layer, rect_action, Color(0.2, 0.68, 0.28, 0.85), "TANAM")
	_make_touch_box(hud_layer, rect_reload, Color(0.75, 0.52, 0.15, 0.85), "RELOAD")
	lbl_seed = _make_touch_box(hud_layer, rect_seed, Color(0.2, 0.25, 0.35, 0.85), "BIBIT: WORTEL")
	lbl_upgrade = _make_touch_box(hud_layer, rect_upgrade, Color(0.35, 0.22, 0.55, 0.85), "PUPUK (40 Koin)")

func _setup_title_menu():
	title_layer = CanvasLayer.new()
	root_node.add_child(title_layer)

	var bg = ColorRect.new()
	bg.rect_size = Vector2(854, 480)
	bg.color = Color(0.08, 0.14, 0.20, 0.75)
	title_layer.add_child(bg)

	var ttl = Label.new()
	ttl.text = "KAZE FARM: CROW SIEGE"
	ttl.rect_position = Vector2(227, 105)
	ttl.rect_size = Vector2(400, 45)
	ttl.align = Label.ALIGN_CENTER
	ttl.valign = Label.VALIGN_CENTER
	title_layer.add_child(ttl)

	var sub = Label.new()
	sub.text = "Tanam & Lindungi Kebun dari Serangan Gagak!"
	sub.rect_position = Vector2(227, 150)
	sub.rect_size = Vector2(400, 30)
	sub.align = Label.ALIGN_CENTER
	sub.valign = Label.VALIGN_CENTER
	title_layer.add_child(sub)

	var btn_start = Button.new()
	btn_start.text = "MULAI GAME"
	btn_start.rect_position = Vector2(317, 210)
	btn_start.rect_size = Vector2(220, 52)
	btn_start.connect("pressed", self, "_on_start_game")
	title_layer.add_child(btn_start)

	var btn_exit = Button.new()
	btn_exit.text = "KELUAR GAME"
	btn_exit.rect_position = Vector2(317, 280)
	btn_exit.rect_size = Vector2(220, 52)
	btn_exit.connect("pressed", self, "_on_quit_game")
	title_layer.add_child(btn_exit)

func _setup_pause_menu():
	pause_layer = CanvasLayer.new()
	root_node.add_child(pause_layer)

	var bg = ColorRect.new()
	bg.rect_size = Vector2(854, 480)
	bg.color = Color(0.05, 0.08, 0.12, 0.80)
	pause_layer.add_child(bg)

	var ttl = Label.new()
	ttl.text = "GAME DIJEDA (PAUSE)"
	ttl.rect_position = Vector2(277, 100)
	ttl.rect_size = Vector2(300, 40)
	ttl.align = Label.ALIGN_CENTER
	ttl.valign = Label.VALIGN_CENTER
	pause_layer.add_child(ttl)

	var btn_resume = Button.new()
	btn_resume.text = "LANJUTKAN"
	btn_resume.rect_position = Vector2(317, 160)
	btn_resume.rect_size = Vector2(220, 48)
	btn_resume.connect("pressed", self, "_on_resume_game")
	pause_layer.add_child(btn_resume)

	var btn_restart = Button.new()
	btn_restart.text = "ULANGI GAME"
	btn_restart.rect_position = Vector2(317, 225)
	btn_restart.rect_size = Vector2(220, 48)
	btn_restart.connect("pressed", self, "_on_restart_game")
	pause_layer.add_child(btn_restart)

	var btn_menu = Button.new()
	btn_menu.text = "MENU UTAMA"
	btn_menu.rect_position = Vector2(317, 290)
	btn_menu.rect_size = Vector2(220, 48)
	btn_menu.connect("pressed", self, "_on_back_to_title")
	pause_layer.add_child(btn_menu)

func _on_start_game():
	_set_state("PLAYING")

func _on_resume_game():
	_set_state("PLAYING")

func _on_restart_game():
	get_tree().reload_current_scene()

func _on_back_to_title():
	get_tree().reload_current_scene()

func _on_quit_game():
	get_tree().quit()

func _input(event):
	if game_state != "PLAYING" and game_state != "GAMEOVER":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var p = event.position
			if rect_shoot.has_point(p):
				_on_shoot()
				return
			if rect_action.has_point(p):
				_on_farm_action()
				return
			if rect_reload.has_point(p):
				_start_reload()
				return
			if rect_seed.has_point(p):
				_on_switch_seed()
				return
			if rect_upgrade.has_point(p):
				_on_buy_upgrade()
				return

			if p.x < 250 and joy_touch_idx == -1:
				joy_touch_idx = event.index
				_update_joystick(p)
			elif p.x >= 250 and look_touch_idx == -1:
				look_touch_idx = event.index
		else:
			if event.index == joy_touch_idx:
				joy_touch_idx = -1
				move_vec = Vector2.ZERO
				joy_knob_pos = joy_center
			elif event.index == look_touch_idx:
				look_touch_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_touch_idx:
			_update_joystick(event.position)
		elif event.index == look_touch_idx:
			yaw -= event.relative.x * 0.0055
			pitch = clamp(pitch - event.relative.y * 0.0055, -1.1, 1.1)

func _update_joystick(touch_pos: Vector2):
	var diff = touch_pos - joy_center
	var clamped = diff.clamped(50.0)
	joy_knob_pos = joy_center + clamped
	move_vec = clamped / 50.0

func _on_switch_seed():
	selected_seed = 1 - selected_seed
	if selected_seed == 0:
		lbl_seed.text = "BIBIT: WORTEL"
	else:
		lbl_seed.text = "BIBIT: TOMAT"

func _on_buy_upgrade():
	if coins < 40:
		lbl_hint.text = "Koin tidak cukup! Butuh 40 Koin."
		return
	coins -= 40
	grow_speed_mult += 0.35
	farm_hp = min(max_farm_hp, farm_hp + 20)
	sfx_plant.play()
	lbl_upgrade.text = "PUPUK Lv.%d (40)" % int(round((grow_speed_mult - 1.0) / 0.35) + 1)

func _start_reload():
	if is_reloading or ammo == max_ammo:
		return
	is_reloading = true
	reload_timer = 1.15
	sfx_plant.play()

func _spawn_hit_spark(pos: Vector3):
	for s in range(5):
		var sp = MeshInstance.new()
		var cm = CubeMesh.new()
		cm.size = Vector3(0.14, 0.14, 0.14)
		sp.mesh = cm
		var mat = SpatialMaterial.new()
		mat.flags_unshaded = true
		mat.albedo_color = Color(0.15, 0.15, 0.18) if s % 2 == 0 else Color(1.0, 0.85, 0.2)
		sp.material_override = mat
		sp.translation = pos
		root_node.add_child(sp)
		var v = Vector3(rand_range(-3.0, 3.0), rand_range(1.5, 4.0), rand_range(-3.0, 3.0))
		hit_sparks.append({"node": sp, "vel": v, "life": 0.45})

func _on_shoot():
	if game_state == "GAMEOVER":
		get_tree().reload_current_scene()
		return
	if is_reloading or shoot_cooldown > 0.0:
		return
	if ammo <= 0:
		_start_reload()
		return

	shoot_cooldown = 0.25
	ammo -= 1
	sfx_shoot.play()
	gun_recoil = 0.13
	flash_timer = 0.06
	muzzle_flash.visible = true

	var ray_orig = cam.global_transform.origin
	var ray_dir = -cam.global_transform.basis.z
	var best_idx = -1
	var best_dist = 48.0

	for i in range(crows.size()):
		var c_pos = crows[i].node.global_transform.origin
		var to_c = c_pos - ray_orig
		var proj = to_c.dot(ray_dir)
		if proj > 0.0 and proj < best_dist:
			var perp = (to_c - ray_dir * proj).length()
			if perp < 1.4:
				best_dist = proj
				best_idx = i

	if best_idx != -1:
		sfx_hit.play()
		var hit_pos = crows[best_idx].node.global_transform.origin
		_spawn_hit_spark(hit_pos)
		crows[best_idx].hp -= gun_damage
		if crows[best_idx].hp <= 0:
			crows[best_idx].node.queue_free()
			crows.remove(best_idx)
			score += 10
			coins += 5
			crows_killed_in_wave += 1
			if crows_killed_in_wave >= crows_per_wave:
				wave_num += 1
				crows_killed_in_wave = 0
				crows_per_wave += 2
				farm_hp = min(max_farm_hp, farm_hp + 15)

	if ammo == 0:
		_start_reload()
func _get_aimed_plot():
	var ray_orig = cam.global_transform.origin
	var ray_dir = -cam.global_transform.basis.z
	if ray_dir.y >= -0.04:
		return null
	var t = (0.1 - ray_orig.y) / ray_dir.y
	if t <= 0.0 or t > 15.0:
		return null
	var hit = ray_orig + ray_dir * t
	for p in plots:
		if abs(hit.x - p.pos.x) <= 1.25 and abs(hit.z - p.pos.z) <= 1.25:
			return p
	return null

func _on_farm_action():
	if game_state != "PLAYING":
		return
	var p = _get_aimed_plot()
	if not p:
		return
	if p.state == 0:
		p.state = 1
		p.grow = 0.25
		p.type = selected_seed
		var packed = res_carrot if selected_seed == 0 else res_tomato
		p.node = _add_glb(packed, root_node, p.pos + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.25, 0.25, 0.25))
		sfx_plant.play()
	elif p.state == 2:
		if p.node:
			p.node.queue_free()
		p.node = null
		p.state = 0
		p.grow = 0.0
		var reward_coins = 15 if p.type == 0 else 22
		coins += reward_coins
		crops_sold += 1
		score += 25
		sfx_plant.play()

func _spawn_crow():
	var side = -15.5 if randf() < 0.5 else 15.5
	var pos = Vector3(side, rand_range(2.3, 4.8), rand_range(-11.0, 2.5))
	var c_node = _add_glb(res_crow, root_node, pos, Vector3.ZERO, Vector3(0.06, 0.06, 0.06))
	if c_node:
		var crow_hp = 1 if wave_num < 3 else 2
		var crow_spd = 2.2 + min(1.8, wave_num * 0.15)
		crows.append({
			"node": c_node,
			"phase": randf() * 6.28,
			"hp": crow_hp,
			"speed": crow_spd
		})

func _update_scenery_motion(delta):
	for cld in clouds:
		cld.node.translation.x += cld.speed * delta
		if cld.node.translation.x > 65.0:
			cld.node.translation.x = -65.0

	for i in range(hit_sparks.size() - 1, -1, -1):
		var sp = hit_sparks[i]
		sp.life -= delta
		sp.vel.y -= 9.8 * delta
		sp.node.translation += sp.vel * delta
		if sp.life <= 0.0:
			sp.node.queue_free()
			hit_sparks.remove(i)

func _update_player_movement(delta):
	player.rotation.y = yaw
	cam.rotation.x = pitch
	var forward = -player.global_transform.basis.z
	var right = player.global_transform.basis.x
	var vel = (forward * -move_vec.y + right * move_vec.x) * 6.2
	player.translation.x = clamp(player.translation.x + vel.x * delta, -12.5, 12.5)
	player.translation.z = clamp(player.translation.z + vel.z * delta, -11.5, 10.5)

	if joy_knob_rect:
		joy_knob_rect.rect_position = joy_knob_pos - Vector2(20, 20)

	gun_recoil = max(0.0, gun_recoil - delta * 0.95)
	gun_holder.translation.z = -0.45 + gun_recoil
	if is_reloading:
		gun_holder.rotation_degrees.x = -35.0
	else:
		gun_holder.rotation_degrees.x = 0.0

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			muzzle_flash.visible = false

func _update_crops(delta):
	for p in plots:
		if p.state == 1:
			var base_rate = 0.13 if p.type == 0 else 0.10
			p.grow = min(1.0, p.grow + delta * base_rate * grow_speed_mult)
			if p.node:
				p.node.scale = Vector3.ONE * p.grow
			if p.grow >= 1.0:
				p.state = 2

	var aimed_p = _get_aimed_plot()
	if aimed_p:
		aim_marker.visible = true
		aim_marker.translation = aimed_p.pos + Vector3(0, 0.06, 0)
		if aimed_p.state == 0:
			lbl_hint.text = "Petak Dibidik: Tekan TANAM"
			lbl_action.text = "TANAM"
		elif aimed_p.state == 1:
			lbl_hint.text = "Tumbuh: %d%%" % int(aimed_p.grow * 100)
			lbl_action.text = "TUNGGU"
		else:
			lbl_hint.text = "Siap Panen! Tekan PANEN"
			lbl_action.text = "PANEN"
	else:
		aim_marker.visible = false
		lbl_action.text = "TANAM"
		lbl_hint.text = "Arahkan titik kuning ke petak untuk menanam"

func _update_crows(delta):
	spawn_timer -= delta
	var max_active = min(8, 4 + wave_num)
	if spawn_timer <= 0.0 and crows.size() < max_active:
		_spawn_crow()
		spawn_timer = max(1.2, 3.6 - wave_num * 0.2)

	for i in range(crows.size() - 1, -1, -1):
		var c = crows[i]
		c.phase += delta * 7.5
		var target = Vector3(0, 0.75, -5.0)
		var dir = (target - c.node.translation).normalized()
		c.node.translation += dir * c.speed * delta
		c.node.translation.y += sin(c.phase) * 0.8 * delta
		c.node.look_at(target, Vector3.UP)
		c.node.rotate_object_local(Vector3.UP, PI)
		c.node.rotate_object_local(Vector3.FORWARD, sin(c.phase) * 0.25)
		if c.node.translation.distance_to(target) < 1.3:
			farm_hp = max(0, farm_hp - 10)
			c.node.queue_free()
			crows.remove(i)
			if farm_hp <= 0:
				_set_state("GAMEOVER")

func _process(delta):
	_update_scenery_motion(delta)

	if game_state != "PLAYING":
		if game_state == "GAMEOVER":
			lbl_status.text = "GAME OVER! Kebun Hancur | Skor: %d" % score
			lbl_wave.text = "Tekan tombol TEMBAK untuk bermain lagi"
		return

	if shoot_cooldown > 0.0:
		shoot_cooldown -= delta

	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			is_reloading = false
			ammo = max_ammo

	_update_player_movement(delta)
	_update_crops(delta)
	_update_crows(delta)

	lbl_status.text = "HP Kebun: %d/%d | Koin: %d | Skor: %d" % [farm_hp, max_farm_hp, coins, score]
	lbl_wave.text = "Wave: %d (%d/%d) | Panen: %d" % [wave_num, crows_killed_in_wave, crows_per_wave, crops_sold]
	if is_reloading:
		lbl_ammo.text = "Peluru: RELOAD..."
	else:
		lbl_ammo.text = "Peluru: %d/%d" % [ammo, max_ammo]
