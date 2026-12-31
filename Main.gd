extends Spatial

const DEV_START_DAY_5 = false

var root_node: Spatial
var player: Spatial
var cam: Camera
var gun_holder: Spatial
var muzzle_flash: MeshInstance
var aim_marker: MeshInstance
var sun_light: DirectionalLight
var world_env: WorldEnvironment
var sky_res: ProceduralSky
var shield_dome: MeshInstance

var plots = []
var barn_plots = []
var crows = []
var dying_crows = []
var hit_sparks = []
var vfx_blasts = []
var clouds = []
var turret_nodes = []
var obstacles = []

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

var day_num = 1
const MAX_DAYS = 10
var is_endless_mode = false
var boss_spawned = false
var boss_defeated = false

var is_night = true
var phase_timer = 150.0
const NIGHT_DURATION = 150.0
const DAY_DURATION = 180.0

var selected_seed = 0
var grow_speed_mult = 1.0
var turret_count = 0
var turret_timer = 0.0
const TURRET_COSTS = [400, 850, 1500, 2400]
const MAX_TURRETS = 4
const PUPUK_COSTS = [80, 180, 320, 500]
const MAX_PUPUK_LV = 5
const GUN_COSTS = [150, 350, 700, 1200]
const MAX_GUN_LV = 5
var gun_lv = 1
var gun_damage = 1

var barn_secret_unlocked = false
var barn_secret_root: Spatial
var mystery_box_pos = Vector3(0.0, 0.0, -22.2)
var spins_left = 3
const MAX_SPINS_PER_NIGHT = 3
const SPIN_COST = 250
var airstrike_charges = 0
var buff_fire_lv = 0
var buff_turret_lv = 0
var buff_shield_lv = 0

var ammo = 6
var max_ammo = 6
var reload_timer = 0.0
var is_reloading = false
var shoot_cooldown = 0.0
var action_cooldown = 0.0
var ui_cooldown = 0.0
var hint_lock_timer = 0.0
var shake_timer = 0.0

var spawn_timer = 2.0
var gun_recoil = 0.0
var flash_timer = 0.0
var barn_heal_cd = 0.0

var hud_layer: CanvasLayer
var title_layer: CanvasLayer
var pause_layer: CanvasLayer
var victory_layer: CanvasLayer

var lbl_status: Label
var lbl_wave: Label
var lbl_ammo: Label
var lbl_buffs: Label
var lbl_phase: Label
var lbl_hint: Label
var lbl_action: Label
var lbl_seed: Label
var lbl_upgrade: Label
var lbl_turret: Label
var lbl_gun: Label
var lbl_airstrike: Label
var lbl_victory_stats: Label
var joy_knob_rect: ColorRect
var cross_rect: ColorRect

var btn_panels = []
var bg_title: ColorRect
var bg_pause: ColorRect
var bg_victory: ColorRect
var title_widgets = []
var pause_widgets = []
var victory_widgets = []

var rect_shoot = Rect2(705, 330, 130, 80)
var rect_action = Rect2(705, 242, 130, 75)
var rect_reload = Rect2(598, 355, 96, 52)
var rect_airstrike = Rect2(598, 294, 96, 52)
var rect_seed = Rect2(702, 12, 135, 32)
var rect_upgrade = Rect2(702, 48, 135, 32)
var rect_turret = Rect2(702, 84, 135, 32)
var rect_gun = Rect2(702, 120, 135, 32)

var sfx_shoot: AudioStreamPlayer
var sfx_hit: AudioStreamPlayer
var sfx_plant: AudioStreamPlayer

var res_barn = load("res://assets/Barn.glb")
var res_fence = load("res://assets/Fence.glb")
var res_revolver = load("res://assets/Revolver.glb")
var res_crow = load("res://assets/Crow.glb")
var res_carrot = load("res://assets/Carrot.glb")
var res_tomato = load("res://assets/Tomato.glb")

const SAVE_PATH = "user://kazefarm_save.json"
func _ready():
	randomize()
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	root_node = self
	_setup_audio()
	_setup_environment()
	_setup_world()
	_setup_barn_secret_room()
	_setup_scenery()
	_setup_player()
	_setup_hud()
	_setup_title_menu()
	_setup_pause_menu()
	_setup_victory_menu()
	_load_game()
	if DEV_START_DAY_5:
		day_num = 5
		is_night = true
		phase_timer = NIGHT_DURATION
		coins = max(coins, 2500)
		barn_secret_unlocked = false
	_sync_barn_secret_state()
	_apply_phase_visuals()
	_layout_ui()
	get_tree().get_root().connect("size_changed", self, "_layout_ui")
	_set_state("TITLE")

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST or what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST:
		_save_game()
		if game_state == "PLAYING":
			_set_state("PAUSED")
		elif game_state == "PAUSED":
			_set_state("PLAYING")

func _unhandled_key_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_BACK or event.scancode == KEY_ESCAPE:
			get_tree().set_input_as_handled()
			_save_game()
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
	if victory_layer:
		victory_layer.visible = (game_state == "VICTORY")
	if hud_layer:
		hud_layer.visible = (game_state == "PLAYING" or game_state == "GAMEOVER")

func _save_game():
	var plot_data = []
	for p in plots:
		plot_data.append({"state": p.state, "grow": p.grow, "type": p.type})
	var bplot_data = []
	for bp in barn_plots:
		bplot_data.append({"state": bp.state, "grow": bp.grow})
	var data = {
		"score": score,
		"coins": coins,
		"crops_sold": crops_sold,
		"farm_hp": farm_hp,
		"wave_num": wave_num,
		"day_num": day_num,
		"is_endless_mode": is_endless_mode,
		"boss_defeated": boss_defeated,
		"crows_killed": crows_killed_in_wave,
		"crows_per_wave": crows_per_wave,
		"grow_speed_mult": grow_speed_mult,
		"turret_count": turret_count,
		"gun_lv": gun_lv,
		"is_night": is_night,
		"phase_timer": phase_timer,
		"barn_secret_unlocked": barn_secret_unlocked,
		"spins_left": spins_left,
		"airstrike_charges": airstrike_charges,
		"buff_fire_lv": buff_fire_lv,
		"buff_turret_lv": buff_turret_lv,
		"buff_shield_lv": buff_shield_lv,
		"plots": plot_data,
		"barn_plots": bplot_data
	}
	var f = File.new()
	if f.open(SAVE_PATH, File.WRITE) == OK:
		f.store_string(to_json(data))
		f.close()

func _load_game():
	var f = File.new()
	if not f.file_exists(SAVE_PATH):
		_refresh_pupuk_label()
		_refresh_turret_label()
		_refresh_gun_label()
		return
	if f.open(SAVE_PATH, File.READ) != OK:
		return
	var parsed = parse_json(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	score = int(parsed.get("score", 0))
	coins = int(parsed.get("coins", 50))
	crops_sold = int(parsed.get("crops_sold", 0))
	farm_hp = int(parsed.get("farm_hp", 100))
	if farm_hp <= 0:
		farm_hp = 100
	wave_num = int(parsed.get("wave_num", 1))
	day_num = int(parsed.get("day_num", 1))
	is_endless_mode = bool(parsed.get("is_endless_mode", false))
	boss_defeated = bool(parsed.get("boss_defeated", false))
	crows_killed_in_wave = int(parsed.get("crows_killed", 0))
	crows_per_wave = int(parsed.get("crows_per_wave", 6))
	grow_speed_mult = float(parsed.get("grow_speed_mult", 1.0))
	gun_lv = int(parsed.get("gun_lv", 1))
	var saved_turrets = int(parsed.get("turret_count", 0))
	for t in range(min(MAX_TURRETS, saved_turrets)):
		_build_turret_unit()
	is_night = bool(parsed.get("is_night", true))
	phase_timer = float(parsed.get("phase_timer", NIGHT_DURATION))
	barn_secret_unlocked = bool(parsed.get("barn_secret_unlocked", day_num >= 5))
	spins_left = int(parsed.get("spins_left", MAX_SPINS_PER_NIGHT))
	airstrike_charges = int(parsed.get("airstrike_charges", 0))
	buff_fire_lv = int(parsed.get("buff_fire_lv", 0))
	buff_turret_lv = int(parsed.get("buff_turret_lv", 0))
	buff_shield_lv = int(parsed.get("buff_shield_lv", 0))

	_refresh_pupuk_label()
	_refresh_turret_label()
	_refresh_gun_label()
	ammo = max_ammo

	var saved_plots = parsed.get("plots", [])
	for i in range(min(plots.size(), saved_plots.size())):
		var sp = saved_plots[i]
		var st = int(sp.get("state", 0))
		plots[i].state = st
		plots[i].grow = float(sp.get("grow", 0.0))
		plots[i].type = int(sp.get("type", 0))
		if plots[i].node:
			plots[i].node.queue_free()
			plots[i].node = null
		if st > 0:
			var packed = res_carrot if plots[i].type == 0 else res_tomato
			var sc = max(0.25, plots[i].grow)
			var y_off = 0.28 if st == 2 else 0.05
			plots[i].node = _add_glb(packed, root_node, plots[i].pos + Vector3(0, y_off, 0), Vector3.ZERO, Vector3(sc, sc, sc))
			_tint_crop(plots[i].node, plots[i].type)

	var saved_bplots = parsed.get("barn_plots", [])
	for j in range(min(barn_plots.size(), saved_bplots.size())):
		var sbp = saved_bplots[j]
		var bst = int(sbp.get("state", 0))
		barn_plots[j].state = bst
		barn_plots[j].grow = float(sbp.get("grow", 0.0))
		if barn_plots[j].node:
			barn_plots[j].node.queue_free()
			barn_plots[j].node = null
		if bst > 0:
			var bsc = max(0.25, barn_plots[j].grow)
			var by_off = 0.28 if bst == 2 else 0.05
			barn_plots[j].node = _add_glb(res_carrot, barn_secret_root, barn_plots[j].pos + Vector3(0, by_off, 0), Vector3.ZERO, Vector3(bsc, bsc, bsc))
			_tint_crow(barn_plots[j].node, Color(0.85, 0.25, 1.0))

func _reset_save_data():
	var dir = Directory.new()
	if dir.file_exists(SAVE_PATH):
		dir.remove(SAVE_PATH)
	get_tree().reload_current_scene()

func _setup_audio():
	sfx_shoot = AudioStreamPlayer.new()
	sfx_shoot.stream = load("res://shoot.wav")
	sfx_shoot.volume_db = -2.0
	root_node.add_child(sfx_shoot)

	sfx_hit = AudioStreamPlayer.new()
	sfx_hit.stream = load("res://crow_hit.wav")
	root_node.add_child(sfx_hit)

	sfx_plant = AudioStreamPlayer.new()
	sfx_plant.stream = load("res://plant.wav")
	sfx_plant.volume_db = -3.0
	root_node.add_child(sfx_plant)

func _setup_environment():
	world_env = WorldEnvironment.new()
	var env = Environment.new()
	sky_res = ProceduralSky.new()
	sky_res.sun_latitude = 38.0
	sky_res.sun_longitude = 35.0
	env.background_mode = Environment.BG_SKY
	env.background_sky = sky_res
	env.ambient_light_color = Color(0.85, 0.88, 0.92)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_depth_begin = 32.0
	env.fog_depth_end = 90.0
	world_env.environment = env
	root_node.add_child(world_env)

	sun_light = DirectionalLight.new()
	sun_light.rotation_degrees = Vector3(-52, 35, 0)
	sun_light.shadow_enabled = false
	root_node.add_child(sun_light)

func _apply_phase_visuals():
	if not sky_res or not world_env or not sun_light:
		return
	if is_night:
		sky_res.sky_top_color = Color(0.05, 0.08, 0.18)
		sky_res.sky_horizon_color = Color(0.14, 0.20, 0.35)
		sky_res.ground_horizon_color = Color(0.12, 0.22, 0.16)
		world_env.environment.fog_color = Color(0.14, 0.20, 0.35)
		world_env.environment.ambient_light_energy = 0.55
		sun_light.light_color = Color(0.55, 0.68, 0.95)
		sun_light.light_energy = 0.65
	elif day_num == MAX_DAYS and not is_endless_mode:
		sky_res.sky_top_color = Color(0.45, 0.12, 0.10)
		sky_res.sky_horizon_color = Color(0.88, 0.36, 0.18)
		sky_res.ground_horizon_color = Color(0.48, 0.32, 0.22)
		world_env.environment.fog_color = Color(0.88, 0.36, 0.18)
		world_env.environment.ambient_light_energy = 0.78
		sun_light.light_color = Color(1.0, 0.52, 0.30)
		sun_light.light_energy = 1.15
	else:
		sky_res.sky_top_color = Color(0.18, 0.56, 0.95)
		sky_res.sky_horizon_color = Color(0.72, 0.89, 0.98)
		sky_res.ground_horizon_color = Color(0.55, 0.78, 0.55)
		world_env.environment.fog_color = Color(0.72, 0.89, 0.98)
		world_env.environment.ambient_light_energy = 0.85
		sun_light.light_color = Color(1.0, 0.97, 0.90)
		sun_light.light_energy = 1.15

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

func _setup_barn_materials(node: Node):
	if node is MeshInstance and node.mesh != null:
		for s in range(node.mesh.get_surface_count()):
			var mat = node.get_active_material(s)
			if mat is SpatialMaterial:
				var dup = mat.duplicate()
				var mname = dup.resource_name.to_lower()
				var col = dup.albedo_color
				var is_dark = (col.r < 0.24 and col.g < 0.24 and col.b < 0.24)
				if "door" in mname or "window" in mname or "glass" in mname or "black" in mname or is_dark:
					dup.flags_transparent = true
					dup.albedo_color = Color(0, 0, 0, 0)
					dup.params_cull_mode = SpatialMaterial.CULL_FRONT
				else:
					dup.params_cull_mode = SpatialMaterial.CULL_DISABLED
				node.set_surface_material(s, dup)
	for child in node.get_children():
		_setup_barn_materials(child)

func _make_noise_tex(base_col: Color, var_amt: float) -> ImageTexture:
	var img = Image.new()
	img.create(64, 64, false, Image.FORMAT_RGB8)
	img.lock()
	for y in range(64):
		for x in range(64):
			var n = rand_range(-var_amt, var_amt)
			var c = Color(
				clamp(base_col.r + n, 0.0, 1.0),
				clamp(base_col.g + n, 0.0, 1.0),
				clamp(base_col.b + n, 0.0, 1.0)
			)
			img.set_pixel(x, y, c)
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_REPEAT)
	return tex

func _decorate_inside_fence():
	var grass_tuft_cols = [Color(0.18, 0.56, 0.18), Color(0.32, 0.74, 0.24), Color(0.24, 0.64, 0.20)]
	var flower_cols = [Color(1.0, 0.85, 0.15), Color(0.95, 0.30, 0.25), Color(1.0, 1.0, 0.95)]

	for g in range(42):
		var gx = rand_range(-13.8, 13.8)
		var gz = rand_range(-12.2, 11.2)
		if abs(gx) < 2.4:
			continue
		var on_plot = false
		for p in plots:
			if abs(gx - p.pos.x) < 1.6 and abs(gz - p.pos.z) < 1.6:
				on_plot = true
				break
		if on_plot:
			continue
		_make_box_mesh(Vector3(gx, 0.14, gz), Vector3(0.45, 0.28, 0.45), grass_tuft_cols[g % 3], Vector3(0, rand_range(0, 45), 0))
		if g % 3 == 0:
			_make_box_mesh(Vector3(gx, 0.30, gz), Vector3(0.18, 0.12, 0.18), flower_cols[g % 3])

	for s in range(18):
		var side = -2.2 if s % 2 == 0 else 2.2
		var sz_pos = -12.0 + s * 1.3
		_make_box_mesh(Vector3(side + rand_range(-0.2, 0.2), 0.08, sz_pos), Vector3(0.35, 0.16, 0.32), Color(0.55, 0.56, 0.58), Vector3(0, rand_range(0, 60), 0))

	_make_box_mesh(Vector3(-11.5, 0.45, -10.5), Vector3(1.6, 0.9, 1.2), Color(0.88, 0.76, 0.25))
	_make_box_mesh(Vector3(-10.1, 0.40, -10.8), Vector3(1.3, 0.8, 1.1), Color(0.82, 0.70, 0.22), Vector3(0, 15, 0))
	_make_box_mesh(Vector3(-10.8, 1.15, -10.6), Vector3(1.3, 0.7, 1.1), Color(0.90, 0.78, 0.28))
	_make_box_mesh(Vector3(11.2, 0.45, -10.5), Vector3(1.1, 0.9, 1.1), Color(0.52, 0.33, 0.16))
	_make_box_mesh(Vector3(12.4, 0.45, -10.2), Vector3(1.1, 0.9, 1.1), Color(0.48, 0.30, 0.14))

func _make_box_mesh(pos: Vector3, sz: Vector3, col: Color, rot_deg = Vector3.ZERO, parent_override = null) -> MeshInstance:
	var mi = MeshInstance.new()
	var cm = CubeMesh.new()
	cm.size = sz
	mi.mesh = cm
	var mat = SpatialMaterial.new()
	mat.albedo_color = col
	mi.material_override = mat
	mi.translation = pos
	mi.rotation_degrees = rot_deg
	var target_parent = parent_override if parent_override != null else root_node
	target_parent.add_child(mi)
	return mi

func _setup_world():
	var ground = MeshInstance.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(180, 180)
	ground.mesh = pm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.24, 0.56, 0.20)
	mat.albedo_texture = _make_noise_tex(Color(0.24, 0.56, 0.20), 0.04)
	mat.uv1_scale = Vector3(24, 24, 1)
	mat.roughness = 1.0
	mat.params_specular_mode = SpatialMaterial.SPECULAR_DISABLED
	ground.material_override = mat
	root_node.add_child(ground)

	var inner_yard = MeshInstance.new()
	var iy_pm = PlaneMesh.new()
	iy_pm.size = Vector2(31.0, 26.0)
	inner_yard.mesh = iy_pm
	var iy_mat = SpatialMaterial.new()
	iy_mat.albedo_color = Color(0.35, 0.74, 0.26)
	iy_mat.albedo_texture = _make_noise_tex(Color(0.35, 0.74, 0.26), 0.06)
	iy_mat.uv1_scale = Vector3(12, 10, 1)
	iy_mat.roughness = 1.0
	iy_mat.params_specular_mode = SpatialMaterial.SPECULAR_DISABLED
	inner_yard.material_override = iy_mat
	inner_yard.translation = Vector3(0, 0.006, -0.5)
	root_node.add_child(inner_yard)

	var path_mesh = MeshInstance.new()
	var path_pm = PlaneMesh.new()
	path_pm.size = Vector2(4.2, 34.0)
	path_mesh.mesh = path_pm
	var path_mat = SpatialMaterial.new()
	path_mat.albedo_color = Color(0.66, 0.54, 0.36)
	path_mat.albedo_texture = _make_noise_tex(Color(0.66, 0.54, 0.36), 0.06)
	path_mat.uv1_scale = Vector3(4, 20, 1)
	path_mesh.material_override = path_mat
	path_mesh.translation = Vector3(0, 0.012, -6.5)
	root_node.add_child(path_mesh)

	var barn = _add_glb(res_barn, root_node, Vector3(0, 0, -21.0), Vector3(0, 0, 0), Vector3(1.0, 1.0, 1.0))
	if barn != null:
		var m_node = _find_first_mesh(barn)
		if m_node != null:
			var aabb = m_node.mesh.get_aabb()
			var fit = 7.8 / max(0.001, aabb.size.y)
			barn.scale = Vector3(fit, fit, fit)
			barn.translation.y = (-aabb.position.y * fit) - 0.85
		else:
			barn.scale = Vector3(6.2, 6.2, 6.2)
			barn.translation.y = 2.35
		_setup_barn_materials(barn)

	var barn_lamp = OmniLight.new()
	barn_lamp.translation = Vector3(0, 2.8, -21.0)
	barn_lamp.light_color = Color(1.0, 0.90, 0.70)
	barn_lamp.light_energy = 1.2
	barn_lamp.omni_range = 10.0
	root_node.add_child(barn_lamp)

	for i in range(-5, 6):
		if abs(i) > 1:
			_add_glb(res_fence, root_node, Vector3(i * 3.0, 0, -13.5), Vector3.ZERO, Vector3(1.15, 1.15, 1.15))
		_add_glb(res_fence, root_node, Vector3(i * 3.0, 0, 12.5), Vector3.ZERO, Vector3(1.15, 1.15, 1.15))

	for j in range(-4, 5):
		_add_glb(res_fence, root_node, Vector3(-15.5, 0, j * 3.0), Vector3(0, 90, 0), Vector3(1.15, 1.15, 1.15))
		_add_glb(res_fence, root_node, Vector3(15.5, 0, j * 3.0), Vector3(0, 90, 0), Vector3(1.15, 1.15, 1.15))

	var soil_mat = SpatialMaterial.new()
	soil_mat.albedo_color = Color(0.36, 0.22, 0.12)
	var plot_coords = [
		Vector3(-5.8, 0.05, -3.2), Vector3(-3.0, 0.05, -3.2), Vector3(3.0, 0.05, -3.2),
		Vector3(5.8, 0.05, -3.2), Vector3(-4.4, 0.05, -7.2), Vector3(4.4, 0.05, -7.2)
	]
	for p_pos in plot_coords:
		var box = MeshInstance.new()
		var cm = CubeMesh.new()
		cm.size = Vector3(2.2, 0.1, 2.2)
		box.mesh = cm
		box.material_override = soil_mat
		box.translation = p_pos
		root_node.add_child(box)
		plots.append({"pos": p_pos, "state": 0, "grow": 0.0, "type": 0, "node": null})

	aim_marker = MeshInstance.new()
	var am_mesh = CubeMesh.new()
	am_mesh.size = Vector3(2.28, 0.03, 2.28)
	aim_marker.mesh = am_mesh
	var am_mat = SpatialMaterial.new()
	am_mat.flags_unshaded = true
	am_mat.flags_transparent = true
	am_mat.albedo_color = Color(1.0, 0.92, 0.2, 0.50)
	aim_marker.material_override = am_mat
	aim_marker.visible = false
	root_node.add_child(aim_marker)
	_decorate_inside_fence()

	shield_dome = MeshInstance.new()
	var s_mesh = SphereMesh.new()
	s_mesh.radius = 8.2
	s_mesh.height = 6.5
	shield_dome.mesh = s_mesh
	var s_mat = SpatialMaterial.new()
	s_mat.flags_unshaded = true
	s_mat.flags_transparent = true
	s_mat.params_cull_mode = SpatialMaterial.CULL_DISABLED
	s_mat.albedo_color = Color(0.15, 0.78, 1.0, 0.22)
	shield_dome.material_override = s_mat
	shield_dome.translation = Vector3(0.0, 0.2, -5.0)
	shield_dome.visible = false
	root_node.add_child(shield_dome)

	_make_box_mesh(Vector3(-11.5, 0.45, -10.5), Vector3(1.6, 0.9, 1.2), Color(0.88, 0.76, 0.25))
	_make_box_mesh(Vector3(-10.1, 0.40, -10.8), Vector3(1.3, 0.8, 1.1), Color(0.82, 0.70, 0.22), Vector3(0, 15, 0))
	_make_box_mesh(Vector3(-10.8, 1.15, -10.6), Vector3(1.3, 0.7, 1.1), Color(0.90, 0.78, 0.28))
	obstacles.append(Rect2(-12.7, -11.6, 3.6, 2.0))

	_make_box_mesh(Vector3(11.2, 0.45, -10.5), Vector3(1.1, 0.9, 1.1), Color(0.52, 0.33, 0.16))
	_make_box_mesh(Vector3(12.4, 0.45, -10.2), Vector3(1.1, 0.9, 1.1), Color(0.48, 0.30, 0.14))
	obstacles.append(Rect2(10.3, -11.4, 3.0, 2.0))
func _setup_barn_secret_room():
	barn_secret_root = Spatial.new()
	barn_secret_root.visible = false
	root_node.add_child(barn_secret_root)

	var purple_lamp = OmniLight.new()
	purple_lamp.translation = Vector3(0.0, 2.7, -21.0)
	purple_lamp.light_color = Color(0.75, 0.25, 1.0)
	purple_lamp.light_energy = 1.6
	purple_lamp.omni_range = 8.0
	barn_secret_root.add_child(purple_lamp)

	_make_box_mesh(mystery_box_pos + Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.0), Color(0.32, 0.16, 0.45), Vector3.ZERO, barn_secret_root)
	var chest_top = _make_box_mesh(mystery_box_pos + Vector3(0, 1.02, 0), Vector3(0.95, 0.35, 0.65), Color(1.0, 0.80, 0.15), Vector3.ZERO, barn_secret_root)
	if chest_top.material_override is SpatialMaterial:
		chest_top.material_override.emission_enabled = true
		chest_top.material_override.emission = Color(0.85, 0.65, 0.10)
		chest_top.material_override.emission_energy = 0.6

	var bsoil_mat = SpatialMaterial.new()
	bsoil_mat.albedo_color = Color(0.28, 0.14, 0.38)
	var bcoords = [Vector3(-2.1, 0.05, -20.5), Vector3(2.1, 0.05, -20.5)]
	for bp_pos in bcoords:
		var box = MeshInstance.new()
		var cm = CubeMesh.new()
		cm.size = Vector3(1.4, 0.1, 1.6)
		box.mesh = cm
		box.material_override = bsoil_mat
		box.translation = bp_pos
		barn_secret_root.add_child(box)
		barn_plots.append({"pos": bp_pos, "state": 0, "grow": 0.0, "node": null})

func _sync_barn_secret_state():
	if day_num >= 5 and not barn_secret_unlocked:
		barn_secret_unlocked = true
		spins_left = MAX_SPINS_PER_NIGHT
		hint_lock_timer = 6.5
		if lbl_hint:
			lbl_hint.text = "MALAM KE-5: RUANG RAHASIA DI DALAM BARN TERBUKA!"
	if barn_secret_root:
		barn_secret_root.visible = barn_secret_unlocked

func _setup_scenery():
	for i in range(16):
		var ang = (float(i) / 16.0) * PI * 2.0
		var dist = rand_range(46.0, 58.0)
		var hh = rand_range(8.0, 15.0)
		_make_box_mesh(Vector3(cos(ang) * dist, hh * 0.45, sin(ang) * dist), Vector3(20.0, hh, 20.0), Color(0.22, 0.56, 0.22))

	var tree_spots = [
		Vector3(-19, 0, -16), Vector3(19, 0, -16), Vector3(-21, 0, -4), Vector3(21, 0, -4),
		Vector3(-20, 0, 8), Vector3(20, 0, 8), Vector3(-14, 0, -25), Vector3(14, 0, -25),
		Vector3(-16, 0, 17), Vector3(16, 0, 17), Vector3(-7, 0, 18), Vector3(7, 0, 18)
	]
	for t in tree_spots:
		_make_box_mesh(t + Vector3(0, 1.1, 0), Vector3(0.55, 2.2, 0.55), Color(0.42, 0.26, 0.14))
		_make_box_mesh(t + Vector3(0, 3.2, 0), Vector3(2.8, 2.2, 2.8), Color(0.16, 0.52, 0.18))
		_make_box_mesh(t + Vector3(0, 4.5, 0), Vector3(1.9, 1.5, 1.9), Color(0.22, 0.62, 0.22))

	var cloud_mat = SpatialMaterial.new()
	cloud_mat.flags_unshaded = true
	cloud_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.90)
	for c in range(8):
		var cn = MeshInstance.new()
		var cm = CubeMesh.new()
		cm.size = Vector3(10.0, 1.8, 6.0)
		cn.mesh = cm
		cn.material_override = cloud_mat
		cn.translation = Vector3(rand_range(-50.0, 50.0), rand_range(22.0, 29.0), rand_range(-50.0, 30.0))
		root_node.add_child(cn)
		clouds.append({"node": cn, "speed": rand_range(0.7, 1.3)})

func _setup_player():
	player = Spatial.new()
	player.translation = Vector3(0, 1.65, 5.5)
	root_node.add_child(player)

	cam = Camera.new()
	cam.fov = 70.0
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
	var panel = Panel.new()
	panel.rect_position = r.position
	panel.rect_size = r.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.border_color = Color(1.0, 1.0, 1.0, 0.55)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	panel.add_stylebox_override("panel", sb)
	parent.add_child(panel)

	var f_scale = 0.85 if r.size.y < 60 else 1.0
	var lbl = Label.new()
	lbl.text = txt
	lbl.rect_position = r.position
	lbl.rect_size = r.size / f_scale
	lbl.rect_scale = Vector2(f_scale, f_scale)
	lbl.align = Label.ALIGN_CENTER
	lbl.valign = Label.VALIGN_CENTER
	lbl.clip_text = true
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)

	btn_panels.append({"panel": panel, "lbl": lbl})
	return lbl

func _setup_hud():
	hud_layer = CanvasLayer.new()
	root_node.add_child(hud_layer)

	lbl_status = Label.new()
	lbl_status.rect_position = Vector2(16, 10)
	hud_layer.add_child(lbl_status)

	lbl_wave = Label.new()
	lbl_wave.rect_position = Vector2(16, 30)
	hud_layer.add_child(lbl_wave)

	lbl_ammo = Label.new()
	lbl_ammo.rect_position = Vector2(16, 50)
	hud_layer.add_child(lbl_ammo)

	lbl_buffs = Label.new()
	lbl_buffs.rect_position = Vector2(16, 70)
	hud_layer.add_child(lbl_buffs)

	lbl_phase = Label.new()
	lbl_phase.rect_position = Vector2(287, 10)
	lbl_phase.rect_size = Vector2(280, 26)
	lbl_phase.align = Label.ALIGN_CENTER
	hud_layer.add_child(lbl_phase)

	lbl_hint = Label.new()
	lbl_hint.rect_position = Vector2(187, 398)
	lbl_hint.rect_size = Vector2(480, 26)
	lbl_hint.align = Label.ALIGN_CENTER
	hud_layer.add_child(lbl_hint)

	cross_rect = ColorRect.new()
	cross_rect.rect_size = Vector2(6, 6)
	cross_rect.rect_position = Vector2(424, 237)
	cross_rect.color = Color(1, 1, 0.2, 0.95)
	hud_layer.add_child(cross_rect)

	var joy_bg = ColorRect.new()
	joy_bg.rect_size = Vector2(116, 116)
	joy_bg.rect_position = joy_center - Vector2(58, 58)
	joy_bg.color = Color(1, 1, 1, 0.18)
	hud_layer.add_child(joy_bg)

	joy_knob_rect = ColorRect.new()
	joy_knob_rect.rect_size = Vector2(40, 40)
	joy_knob_rect.rect_position = joy_center - Vector2(20, 20)
	joy_knob_rect.color = Color(1, 1, 1, 0.55)
	hud_layer.add_child(joy_knob_rect)

	_make_touch_box(hud_layer, rect_shoot, Color(0.85, 0.22, 0.2, 0.85), "TEMBAK")
	lbl_action = _make_touch_box(hud_layer, rect_action, Color(0.2, 0.68, 0.28, 0.85), "TANAM")
	_make_touch_box(hud_layer, rect_reload, Color(0.75, 0.52, 0.15, 0.85), "RELOAD")
	lbl_airstrike = _make_touch_box(hud_layer, rect_airstrike, Color(0.85, 0.35, 0.10, 0.85), "BOM (0)")
	lbl_seed = _make_touch_box(hud_layer, rect_seed, Color(0.2, 0.25, 0.35, 0.85), "BIBIT: WORTEL")
	lbl_upgrade = _make_touch_box(hud_layer, rect_upgrade, Color(0.35, 0.22, 0.55, 0.85), "PUPUK Lv.1 (80)")
	lbl_turret = _make_touch_box(hud_layer, rect_turret, Color(0.18, 0.45, 0.62, 0.85), "TURRET 0/4 (400)")
	lbl_gun = _make_touch_box(hud_layer, rect_gun, Color(0.62, 0.24, 0.24, 0.85), "GUN Lv.1 (150)")

func _setup_title_menu():
	title_layer = CanvasLayer.new()
	root_node.add_child(title_layer)

	bg_title = ColorRect.new()
	bg_title.rect_size = Vector2(854, 480)
	bg_title.color = Color(0.08, 0.14, 0.20, 0.75)
	title_layer.add_child(bg_title)

	var ttl = Label.new()
	ttl.text = "KAZE FARM: CROW SIEGE"
	ttl.rect_position = Vector2(227, 80)
	ttl.rect_size = Vector2(400, 40)
	ttl.align = Label.ALIGN_CENTER
	title_layer.add_child(ttl)
	title_widgets.append(ttl)

	var sub = Label.new()
	sub.text = "Bertahan 10 Hari & Kalahkan Raja Gagak untuk Tamat!"
	sub.rect_position = Vector2(177, 122)
	sub.rect_size = Vector2(500, 28)
	sub.align = Label.ALIGN_CENTER
	title_layer.add_child(sub)
	title_widgets.append(sub)

	var btn_start = Button.new()
	btn_start.text = "MULAI GAME"
	btn_start.rect_position = Vector2(317, 175)
	btn_start.rect_size = Vector2(220, 46)
	btn_start.connect("pressed", self, "_on_start_game")
	title_layer.add_child(btn_start)
	title_widgets.append(btn_start)

	var btn_reset = Button.new()
	btn_reset.text = "RESET DATA SAVE"
	btn_reset.rect_position = Vector2(317, 236)
	btn_reset.rect_size = Vector2(220, 44)
	btn_reset.connect("pressed", self, "_reset_save_data")
	title_layer.add_child(btn_reset)
	title_widgets.append(btn_reset)

	var btn_exit = Button.new()
	btn_exit.text = "KELUAR GAME"
	btn_exit.rect_position = Vector2(317, 295)
	btn_exit.rect_size = Vector2(220, 46)
	btn_exit.connect("pressed", self, "_on_quit_game")
	title_layer.add_child(btn_exit)
	title_widgets.append(btn_exit)

func _setup_pause_menu():
	pause_layer = CanvasLayer.new()
	root_node.add_child(pause_layer)

	bg_pause = ColorRect.new()
	bg_pause.rect_size = Vector2(854, 480)
	bg_pause.color = Color(0.05, 0.08, 0.12, 0.80)
	pause_layer.add_child(bg_pause)

	var ttl = Label.new()
	ttl.text = "GAME DIJEDA (DATA TERSIMPAN)"
	ttl.rect_position = Vector2(257, 90)
	ttl.rect_size = Vector2(340, 40)
	ttl.align = Label.ALIGN_CENTER
	pause_layer.add_child(ttl)
	pause_widgets.append(ttl)

	var btn_resume = Button.new()
	btn_resume.text = "LANJUTKAN"
	btn_resume.rect_position = Vector2(317, 150)
	btn_resume.rect_size = Vector2(220, 46)
	btn_resume.connect("pressed", self, "_on_resume_game")
	pause_layer.add_child(btn_resume)
	pause_widgets.append(btn_resume)

	var btn_menu = Button.new()
	btn_menu.text = "MENU UTAMA"
	btn_menu.rect_position = Vector2(317, 212)
	btn_menu.rect_size = Vector2(220, 46)
	btn_menu.connect("pressed", self, "_on_back_to_title")
	pause_layer.add_child(btn_menu)
	pause_widgets.append(btn_menu)

	var btn_exit = Button.new()
	btn_exit.text = "KELUAR GAME"
	btn_exit.rect_position = Vector2(317, 274)
	btn_exit.rect_size = Vector2(220, 46)
	btn_exit.connect("pressed", self, "_on_quit_game")
	pause_layer.add_child(btn_exit)
	pause_widgets.append(btn_exit)

func _setup_victory_menu():
	victory_layer = CanvasLayer.new()
	root_node.add_child(victory_layer)

	bg_victory = ColorRect.new()
	bg_victory.rect_size = Vector2(854, 480)
	bg_victory.color = Color(0.06, 0.16, 0.10, 0.88)
	victory_layer.add_child(bg_victory)

	var ttl = Label.new()
	ttl.text = "SELAMAT! GAME TAMAT (10 HARI SELESAI)"
	ttl.rect_position = Vector2(177, 65)
	ttl.rect_size = Vector2(500, 36)
	ttl.align = Label.ALIGN_CENTER
	victory_layer.add_child(ttl)
	victory_widgets.append(ttl)

	lbl_victory_stats = Label.new()
	lbl_victory_stats.text = "Raja Gagak Berhasil Dikalahkan!"
	lbl_victory_stats.rect_position = Vector2(177, 108)
	lbl_victory_stats.rect_size = Vector2(500, 72)
	lbl_victory_stats.align = Label.ALIGN_CENTER
	victory_layer.add_child(lbl_victory_stats)
	victory_widgets.append(lbl_victory_stats)

	var btn_endless = Button.new()
	btn_endless.text = "LANJUT ENDLESS MODE (HARI 11+)"
	btn_endless.rect_position = Vector2(287, 195)
	btn_endless.rect_size = Vector2(280, 46)
	btn_endless.connect("pressed", self, "_on_continue_endless")
	victory_layer.add_child(btn_endless)
	victory_widgets.append(btn_endless)

	var btn_new = Button.new()
	btn_new.text = "MAIN BARU (RESET HARI 1)"
	btn_new.rect_position = Vector2(287, 255)
	btn_new.rect_size = Vector2(280, 46)
	btn_new.connect("pressed", self, "_reset_save_data")
	victory_layer.add_child(btn_new)
	victory_widgets.append(btn_new)

	var btn_exit = Button.new()
	btn_exit.text = "KELUAR GAME"
	btn_exit.rect_position = Vector2(287, 315)
	btn_exit.rect_size = Vector2(280, 44)
	btn_exit.connect("pressed", self, "_on_quit_game")
	victory_layer.add_child(btn_exit)
	victory_widgets.append(btn_exit)
	
func _layout_ui():
	var vp = get_viewport().size
	var h = 480.0
	var w = max(854.0, h * (vp.x / max(1.0, vp.y)))
	var dx = w - 854.0

	if bg_title:
		bg_title.rect_size = Vector2(w, h)
	if bg_pause:
		bg_pause.rect_size = Vector2(w, h)
	if bg_victory:
		bg_victory.rect_size = Vector2(w, h)

	for item in title_widgets:
		item.rect_position.x = (w - item.rect_size.x) * 0.5
	for item in pause_widgets:
		item.rect_position.x = (w - item.rect_size.x) * 0.5
	for item in victory_widgets:
		item.rect_position.x = (w - item.rect_size.x) * 0.5

	if cross_rect:
		cross_rect.rect_position = Vector2(w * 0.5 - 3.0, h * 0.5 - 3.0)
	if lbl_phase:
		lbl_phase.rect_position.x = (w - lbl_phase.rect_size.x) * 0.5
	if lbl_hint:
		lbl_hint.rect_position.x = (w - lbl_hint.rect_size.x) * 0.5

	rect_shoot.position.x = 705.0 + dx
	rect_action.position.x = 705.0 + dx
	rect_reload.position.x = 598.0 + dx
	rect_airstrike.position.x = 598.0 + dx
	rect_seed.position.x = 702.0 + dx
	rect_upgrade.position.x = 702.0 + dx
	rect_turret.position.x = 702.0 + dx
	rect_gun.position.x = 702.0 + dx

	var new_x = [
		rect_shoot.position.x,
		rect_action.position.x,
		rect_reload.position.x,
		rect_airstrike.position.x,
		rect_seed.position.x,
		rect_upgrade.position.x,
		rect_turret.position.x,
		rect_gun.position.x
	]
	for i in range(min(btn_panels.size(), new_x.size())):
		btn_panels[i].panel.rect_position.x = new_x[i]
		btn_panels[i].lbl.rect_position.x = new_x[i]


func _on_start_game():
	_set_state("PLAYING")

func _on_resume_game():
	_set_state("PLAYING")

func _on_back_to_title():
	_save_game()
	_set_state("TITLE")

func _on_continue_endless():
	is_endless_mode = true
	day_num = MAX_DAYS + 1
	is_night = true
	spins_left = MAX_SPINS_PER_NIGHT
	phase_timer = NIGHT_DURATION
	_apply_phase_visuals()
	_save_game()
	_set_state("PLAYING")

func _on_quit_game():
	_save_game()
	get_tree().quit()

func _input(event):
	if game_state != "PLAYING" and game_state != "GAMEOVER":
		return
	if event is InputEventMouseButton:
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
			if rect_airstrike.has_point(p):
				if ui_cooldown <= 0.0:
					ui_cooldown = 0.35
					_on_use_airstrike()
				return
			if rect_seed.has_point(p):
				if ui_cooldown <= 0.0:
					ui_cooldown = 0.28
					_on_switch_seed()
				return
			if rect_upgrade.has_point(p):
				if ui_cooldown <= 0.0:
					ui_cooldown = 0.28
					_on_buy_upgrade()
				return
			if rect_turret.has_point(p):
				if ui_cooldown <= 0.0:
					ui_cooldown = 0.28
					_on_buy_turret()
				return
			if rect_gun.has_point(p):
				if ui_cooldown <= 0.0:
					ui_cooldown = 0.28
					_on_buy_gun()
				return

			var split_x = max(250.0, get_viewport().size.x * 0.32)
			if p.x < split_x and joy_touch_idx == -1:
				joy_touch_idx = event.index
				_update_joystick(p)
			elif p.x >= split_x and look_touch_idx == -1:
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
	lbl_seed.text = "BIBIT: WORTEL" if selected_seed == 0 else "BIBIT: TOMAT"

func _get_pupuk_level() -> int:
	return int(round((grow_speed_mult - 1.0) / 0.45)) + 1

func _refresh_pupuk_label():
	if not lbl_upgrade:
		return
	var lv = _get_pupuk_level()
	if lv >= MAX_PUPUK_LV:
		lbl_upgrade.text = "PUPUK MAX (Lv.5)"
	else:
		lbl_upgrade.text = "PUPUK Lv.%d (%d)" % [lv, PUPUK_COSTS[lv - 1]]

func _on_buy_upgrade():
	var lv = _get_pupuk_level()
	if lv >= MAX_PUPUK_LV:
		return
	var cost = PUPUK_COSTS[lv - 1]
	if coins < cost:
		lbl_hint.text = "Koin kurang! Pupuk Lv.%d butuh %d Koin" % [lv + 1, cost]
		return
	coins -= cost
	grow_speed_mult += 0.45
	farm_hp = min(max_farm_hp, farm_hp + 25)
	sfx_plant.play()
	_refresh_pupuk_label()
	_save_game()

func _refresh_gun_label():
	max_ammo = 6 + (gun_lv - 1) * 2
	gun_damage = 1 + int((gun_lv - 1) / 2)
	if not lbl_gun:
		return
	if gun_lv >= MAX_GUN_LV:
		lbl_gun.text = "GUN MAX (Lv.5)"
	else:
		lbl_gun.text = "GUN Lv.%d (%d)" % [gun_lv, GUN_COSTS[gun_lv - 1]]

func _on_buy_gun():
	if gun_lv >= MAX_GUN_LV:
		return
	var cost = GUN_COSTS[gun_lv - 1]
	if coins < cost:
		lbl_hint.text = "Koin kurang! Senjata Lv.%d butuh %d Koin" % [gun_lv + 1, cost]
		return
	coins -= cost
	gun_lv += 1
	_refresh_gun_label()
	ammo = max_ammo
	is_reloading = false
	sfx_plant.play()
	hint_lock_timer = 3.0
	lbl_hint.text = "Senjata Lv.%d! Damage: %d | Peluru: %d" % [gun_lv, gun_damage, max_ammo]
	_save_game()

func _refresh_turret_label():
	if not lbl_turret:
		return
	if turret_count >= MAX_TURRETS:
		lbl_turret.text = "TURRET MAX (4/4)"
	else:
		var cost = TURRET_COSTS[turret_count]
		lbl_turret.text = "TURRET %d/4 (%d)" % [turret_count, cost]

func _build_turret_unit():
	if turret_count >= MAX_TURRETS:
		return
	var spots = [Vector3(-7.8, 0, -1.5), Vector3(7.8, 0, -1.5), Vector3(-7.8, 0, -9.2), Vector3(7.8, 0, -9.2)]
	var pos = spots[turret_count]
	var base = Spatial.new()
	base.translation = pos
	root_node.add_child(base)

	var stand = MeshInstance.new()
	var sc = CubeMesh.new()
	sc.size = Vector3(0.7, 1.3, 0.7)
	stand.mesh = sc
	var smat = SpatialMaterial.new()
	smat.albedo_color = Color(0.42, 0.26, 0.14)
	stand.material_override = smat
	stand.translation = Vector3(0, 0.65, 0)
	base.add_child(stand)

	var head = Spatial.new()
	head.translation = Vector3(0, 1.45, 0)
	base.add_child(head)

	var barrel = MeshInstance.new()
	var bc = CubeMesh.new()
	bc.size = Vector3(0.28, 0.28, 1.1)
	barrel.mesh = bc
	var bmat = SpatialMaterial.new()
	bmat.albedo_color = Color(0.20, 0.24, 0.30)
	barrel.material_override = bmat
	barrel.translation = Vector3(0, 0, -0.35)
	head.add_child(barrel)

	turret_nodes.append({"base": base, "head": head, "barrel_mat": bmat})
	turret_count += 1

func _on_buy_turret():
	if turret_count >= MAX_TURRETS:
		return
	var cost = TURRET_COSTS[turret_count]
	if coins < cost:
		lbl_hint.text = "Koin kurang! Turret berikutnya butuh %d Koin" % cost
		return
	coins -= cost
	_build_turret_unit()
	_refresh_turret_label()
	sfx_plant.play()
	_save_game()

func _on_spin_mystery_box():
	if not barn_secret_unlocked or not is_night:
		return
	if spins_left <= 0:
		hint_lock_timer = 3.0
		lbl_hint.text = "Jatah Spin Malam Ini Habis (0/3)! Tunggu Besok Malam"
		return
	if coins < SPIN_COST:
		hint_lock_timer = 3.0
		lbl_hint.text = "Koin kurang! Spin Peti butuh %d Koin" % SPIN_COST
		return
	coins -= SPIN_COST
	spins_left -= 1
	hint_lock_timer = 4.5
	sfx_plant.play()
	var roll = randi() % 4
	if roll == 0:
		airstrike_charges += 1
		lbl_hint.text = "HADIAH SPIN: +1 BOM AIRSTRIKE! (Total: %d BOM)" % airstrike_charges
	elif roll == 1:
		buff_fire_lv = min(3, buff_fire_lv + 1)
		lbl_hint.text = "HADIAH SPIN: PELURU API Lv.%d (Siang Besok)!" % buff_fire_lv
	elif roll == 2:
		buff_turret_lv = min(3, buff_turret_lv + 1)
		lbl_hint.text = "HADIAH SPIN: TURRET OVERCLOCK Lv.%d (Siang Besok)!" % buff_turret_lv
	else:
		buff_shield_lv = min(3, buff_shield_lv + 1)
		var pct = 50 if buff_shield_lv == 1 else (75 if buff_shield_lv == 2 else 90)
		lbl_hint.text = "HADIAH SPIN: PERISAI KEBUN %d%% Lv.%d (Siang Besok)!" % [pct, buff_shield_lv]
	_save_game()

func _on_use_airstrike():
	if game_state != "PLAYING" or airstrike_charges <= 0:
		hint_lock_timer = 3.0
		lbl_hint.text = "Tidak ada stok BOM! Putar Peti Misteri di Barn saat Malam"
		return
	if is_night or crows.size() == 0:
		hint_lock_timer = 3.0
		lbl_hint.text = "BOM hanya bisa dipakai saat Siang & ada Gagak!"
		return
	airstrike_charges -= 1
	hint_lock_timer = 3.5
	shake_timer = 0.65
	sfx_shoot.play()
	lbl_hint.text = "BOM AIRSTRIKE DILUNCURKAN! LANGIT TERBAKAR!"
	for k in range(14):
		var bpos = Vector3(rand_range(-12.0, 12.0), rand_range(2.0, 6.5), rand_range(-11.0, 4.0))
		_spawn_blast_vfx(bpos, Color(1.0, 0.38, 0.08), 2.4, 0.65)
	for i in range(crows.size() - 1, -1, -1):
		_damage_crow(i, 20)
	_save_game()

func _spawn_blast_vfx(pos: Vector3, col: Color, max_rad = 1.6, dur = 0.45):
	var mi = MeshInstance.new()
	var sm = SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.70
	mi.mesh = sm
	var mat = SpatialMaterial.new()
	mat.flags_unshaded = true
	mat.flags_transparent = true
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mi.material_override = mat
	mi.translation = pos
	root_node.add_child(mi)
	vfx_blasts.append({"node": mi, "mat": mat, "life": dur, "max_life": dur, "max_scale": max_rad / 0.35})

func _start_reload():
	if is_reloading or ammo == max_ammo:
		return
	is_reloading = true
	reload_timer = 1.15
	sfx_plant.play()
func _spawn_crow_feathers(pos: Vector3, is_boss = false):
	var count = 16 if is_boss else 7
	for s in range(count):
		var sp = MeshInstance.new()
		var cm = CubeMesh.new()
		cm.size = Vector3(0.28, 0.08, 0.36) if is_boss else Vector3(0.16, 0.06, 0.24)
		sp.mesh = cm
		var mat = SpatialMaterial.new()
		mat.flags_unshaded = true
		mat.albedo_color = Color(0.95, 0.20, 0.15) if is_boss else (Color(0.12, 0.12, 0.15) if s % 2 == 0 else Color(0.95, 0.80, 0.20))
		sp.material_override = mat
		sp.translation = pos
		root_node.add_child(sp)
		var v = Vector3(rand_range(-4.5, 4.5), rand_range(1.8, 5.0), rand_range(-4.5, 4.5))
		hit_sparks.append({"node": sp, "vel": v, "life": 0.75})

func _tint_crow(node: Node, col: Color, glow_energy = 0.85):
	if node is MeshInstance and node.mesh != null:
		for s in range(node.mesh.get_surface_count()):
			var mat = node.get_active_material(s)
			if mat is SpatialMaterial:
				var dup = mat.duplicate()
				dup.albedo_color = col
				dup.emission_enabled = true
				dup.emission = col
				dup.emission_energy = glow_energy
				node.set_surface_material(s, dup)
	for child in node.get_children():
		_tint_crow(child, col, glow_energy)

func _tint_crop(node: Node, crop_type: int):
	if not node:
		return
	var body_col = Color(1.0, 0.45, 0.08) if crop_type == 0 else Color(0.96, 0.16, 0.14)
	var leaf_col = Color(0.18, 0.82, 0.22)
	var meshes = []
	var stack = [node]
	while stack.size() > 0:
		var cur = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance and cur.mesh != null:
			meshes.append(cur)

	var max_y = -999.0
	for m in meshes:
		var top_y = m.translation.y + m.mesh.get_aabb().end.y
		if top_y > max_y:
			max_y = top_y

	for m in meshes:
		var scount = m.mesh.get_surface_count()
		var m_top = m.translation.y + m.mesh.get_aabb().end.y
		var m_bot = m.translation.y + m.mesh.get_aabb().position.y
		for s in range(scount):
			var mat = m.get_active_material(s)
			var dup = mat.duplicate() if mat is SpatialMaterial else SpatialMaterial.new()
			var mname = dup.resource_name.to_lower()
			var is_leaf = ("leaf" in mname or "green" in mname or "stem" in mname or "top" in mname)
			if not is_leaf:
				if scount > 1:
					is_leaf = (s == scount - 1)
				elif meshes.size() > 1:
					is_leaf = (m_top >= max_y - 0.05 and m_bot > 0.15)
			var col = leaf_col if is_leaf else body_col
			dup.albedo_color = col
			dup.emission_enabled = true
			dup.emission = col
			dup.emission_energy = 0.55
			m.set_surface_material(s, dup)

func _damage_crow(idx: int, dmg = 1):
	if idx < 0 or idx >= crows.size():
		return
	sfx_hit.play()
	var c_obj = crows[idx]
	var is_boss = c_obj.get("is_boss", false)
	var hit_pos = c_obj.node.global_transform.origin
	_spawn_crow_feathers(hit_pos, is_boss)
	c_obj.hp -= dmg
	if is_boss and c_obj.hp > 0:
		lbl_hint.text = "HP RAJA GAGAK: %d / %d" % [c_obj.hp, c_obj.max_hp]
	if c_obj.hp <= 0:
		var base_sc = c_obj.get("base_scale", 0.06)
		dying_crows.append({
			"node": c_obj.node,
			"base_scale": base_sc,
			"vel": Vector3(rand_range(-2.0, 2.0), 3.2, rand_range(-2.0, 2.0)),
			"spin": Vector3(rand_range(8.0, 14.0), rand_range(-10.0, 10.0), rand_range(8.0, 14.0)),
			"life": 1.3
		})
		crows.remove(idx)
		score += 500 if is_boss else 10
		coins += 200 if is_boss else (15 if c_obj.get("variant", 0) == 2 else 5)
		crows_killed_in_wave += 1
		if crows_killed_in_wave >= crows_per_wave:
			wave_num += 1
			crows_killed_in_wave = 0
			crows_per_wave += 2
			farm_hp = min(max_farm_hp, farm_hp + 15)
		if is_boss:
			boss_defeated = true
			_save_game()
			if lbl_victory_stats:
				lbl_victory_stats.text = "Raja Gagak Berhasil Dikalahkan!\nSkor Akhir: %d | Total Panen: %d | Sisa HP Kebun: %d%%" % [score, crops_sold, farm_hp]
			_set_state("VICTORY")
			return
		_save_game()

func _on_shoot():
	if game_state == "GAMEOVER":
		_reset_save_data()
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
	var best_dist = 52.0

	for i in range(crows.size()):
		var c_node = crows[i].node
		var is_boss = crows[i].get("is_boss", false)
		var center = c_node.global_transform.origin
		var fwd = c_node.global_transform.basis.z
		var span = 2.2 if is_boss else 0.85
		var rad = 3.2 if is_boss else 1.65
		var points = [center, center + fwd * span, center - fwd * span]
		for pt in points:
			var to_c = pt - ray_orig
			var proj = to_c.dot(ray_dir)
			if proj > 0.0 and proj < best_dist:
				var perp = (to_c - ray_dir * proj).length()
				if perp < rad:
					best_dist = proj
					best_idx = i
					break

	if best_idx != -1:
		var hit_center = crows[best_idx].node.global_transform.origin
		var active_fire = (not is_night and buff_fire_lv > 0)
		var total_dmg = gun_damage + (buff_fire_lv if active_fire else 0)
		_damage_crow(best_idx, total_dmg)
		if active_fire:
			var blast_rad = 3.5 + buff_fire_lv * 1.2
			_spawn_blast_vfx(hit_center, Color(1.0, 0.35, 0.05), blast_rad * 0.45, 0.42)
			for j in range(crows.size() - 1, -1, -1):
				if crows[j].node.global_transform.origin.distance_to(hit_center) <= blast_rad:
					_damage_crow(j, buff_fire_lv)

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

func _get_aimed_barn_plot():
	if not barn_secret_unlocked:
		return null
	var ray_orig = cam.global_transform.origin
	var ray_dir = -cam.global_transform.basis.z
	if ray_dir.y >= -0.02:
		return null
	var t = (0.1 - ray_orig.y) / ray_dir.y
	if t <= 0.0 or t > 12.0:
		return null
	var hit = ray_orig + ray_dir * t
	for bp in barn_plots:
		if abs(hit.x - bp.pos.x) <= 1.25 and abs(hit.z - bp.pos.z) <= 1.25:
			return bp
	return null

func _is_near_mystery_box() -> bool:
	if not barn_secret_unlocked:
		return false
	var to_box = Vector3(mystery_box_pos.x, 1.1, mystery_box_pos.z) - cam.global_transform.origin
	if to_box.length() > 3.2:
		return false
	var ray_dir = -cam.global_transform.basis.z
	return to_box.normalized().dot(ray_dir) > 0.72
func _on_farm_action():
	if game_state != "PLAYING" or action_cooldown > 0.0:
		return
	var bp = _get_aimed_barn_plot()
	if bp:
		action_cooldown = 0.30
		if bp.state == 0:
			bp.state = 1
			bp.grow = 0.25
			bp.node = _add_glb(res_carrot, barn_secret_root, bp.pos + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.25, 0.25, 0.25))
			_tint_crow(bp.node, Color(0.85, 0.25, 1.0), 1.1)
			sfx_plant.play()
			_save_game()
		elif bp.state == 2:
			coins += 250
			if bp.node:
				bp.node.queue_free()
			bp.node = null
			bp.state = 0
			bp.grow = 0.0
			crops_sold += 1
			score += 100
			hint_lock_timer = 3.0
			sfx_plant.play()
			lbl_hint.text = "Panen Tanaman Kristal! +250 Koin!"
			_save_game()
		return

	if _is_near_mystery_box():
		action_cooldown = 0.35
		_on_spin_mystery_box()
		return

	var p = _get_aimed_plot()
	if not p:
		return
	action_cooldown = 0.30
	if p.state == 0:
		p.state = 1
		p.grow = 0.25
		p.type = selected_seed
		var packed = res_carrot if selected_seed == 0 else res_tomato
		p.node = _add_glb(packed, root_node, p.pos + Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.25, 0.25, 0.25))
		_tint_crop(p.node, selected_seed)
		sfx_plant.play()
		_save_game()
	elif p.state == 2:
		var bonus = (_get_pupuk_level() - 1) * 5
		var swarm_mult = 2 if (day_num >= 7 and not is_night and phase_timer < 110.0 and phase_timer > 45.0) else 1
		coins += ((15 if p.type == 0 else 22) + bonus) * swarm_mult
		if p.node:
			p.node.queue_free()
		p.node = null
		p.state = 0
		p.grow = 0.0
		crops_sold += 1
		score += 25
		sfx_plant.play()
		_save_game()

func _spawn_crow():
	var side = -15.5 if randf() < 0.5 else 15.5
	var pos = Vector3(side, rand_range(2.3, 4.8), rand_range(-11.0, 2.5))
	var variant = 0
	var sc = 0.06
	var hp = 1 if wave_num < 3 else 2
	var spd = 2.2 + min(1.8, wave_num * 0.15)
	var r = randf()
	if day_num >= 5 and r < 0.25:
		variant = 2
		sc = 0.09
		hp = 5 + int(day_num / 3)
		spd = 1.65
	elif day_num >= 3 and r < 0.55:
		variant = 1
		sc = 0.05
		hp = 1 if day_num < 6 else 2
		spd = 3.6 + min(1.4, day_num * 0.12)

	var c_node = _add_glb(res_crow, root_node, pos, Vector3.ZERO, Vector3(sc, sc, sc))
	if c_node:
		if variant == 1:
			_tint_crow(c_node, Color(1.0, 0.85, 0.10), 1.1)
		elif variant == 2:
			_tint_crow(c_node, Color(0.65, 0.82, 1.0), 0.95)
		crows.append({
			"node": c_node,
			"phase": randf() * 6.28,
			"hp": hp,
			"max_hp": hp,
			"speed": spd,
			"variant": variant,
			"base_scale": sc,
			"is_boss": false
		})

func _spawn_boss_crow():
	if boss_spawned:
		return
	boss_spawned = true
	var pos = Vector3(0.0, 5.2, -16.0)
	var sc = 0.24
	var boss_hp = 45
	var c_node = _add_glb(res_crow, root_node, pos, Vector3.ZERO, Vector3(sc, sc, sc))
	if c_node:
		_tint_crow(c_node, Color(1.0, 0.15, 0.15), 1.2)
		crows.append({
			"node": c_node,
			"phase": 0.0,
			"hp": boss_hp,
			"max_hp": boss_hp,
			"speed": 1.45,
			"variant": 99,
			"base_scale": sc,
			"is_boss": true
		})

func _update_turrets(delta):
	if turret_count <= 0:
		return
	var overclock_on = (not is_night and buff_turret_lv > 0)
	for t in turret_nodes:
		var bmat = t.get("barrel_mat", null)
		if bmat is SpatialMaterial:
			bmat.emission_enabled = overclock_on
			bmat.emission = Color(0.15, 0.72, 1.0)
			bmat.emission_energy = 1.1 if overclock_on else 0.0
		if crows.size() > 0:
			var target_c = crows[0].node.global_transform.origin
			t.head.look_at(target_c, Vector3.UP)

	if crows.size() == 0:
		return
	turret_timer -= delta
	if turret_timer <= 0.0:
		var base_cd = max(1.1, 2.8 - turret_count * 0.4)
		var mult = 1.0 + buff_turret_lv * 0.65 if overclock_on else 1.0
		turret_timer = base_cd / mult
		if overclock_on:
			_spawn_blast_vfx(crows[0].node.global_transform.origin, Color(0.20, 0.78, 1.0), 0.9, 0.28)
		sfx_shoot.play()
		_damage_crow(0, 1)

func _process(delta):
	for cld in clouds:
		cld.node.translation.x += cld.speed * delta
		if cld.node.translation.x > 65.0:
			cld.node.translation.x = -65.0

	for i in range(dying_crows.size() - 1, -1, -1):
		var dc = dying_crows[i]
		dc.life -= delta
		dc.vel.y -= 11.5 * delta
		dc.node.translation += dc.vel * delta
		dc.node.rotation += dc.spin * delta
		if dc.node.translation.y < 0.25:
			dc.node.translation.y = 0.25
			dc.vel.x *= 0.85
			dc.vel.z *= 0.85
			dc.spin *= 0.85
		if dc.life <= 0.4:
			var bsc = dc.get("base_scale", 0.06)
			var sc = max(0.001, (dc.life / 0.4) * bsc)
			dc.node.scale = Vector3(sc, sc, sc)
		if dc.life <= 0.0:
			dc.node.queue_free()
			dying_crows.remove(i)

	for i in range(hit_sparks.size() - 1, -1, -1):
		var sp = hit_sparks[i]
		sp.life -= delta
		sp.vel.y -= 9.5 * delta
		sp.node.translation += sp.vel * delta
		if sp.life <= 0.0:
			sp.node.queue_free()
			hit_sparks.remove(i)

	for i in range(vfx_blasts.size() - 1, -1, -1):
		var vb = vfx_blasts[i]
		vb.life -= delta
		var prog = 1.0 - max(0.0, vb.life / vb.max_life)
		var sc = lerp(0.5, vb.max_scale, prog)
		vb.node.scale = Vector3(sc, sc, sc)
		vb.mat.albedo_color.a = (1.0 - prog) * 0.85
		if vb.life <= 0.0:
			vb.node.queue_free()
			vfx_blasts.remove(i)

	if game_state != "PLAYING":
		if game_state == "GAMEOVER":
			lbl_status.text = "GAME OVER! Kebun Hancur | Skor: %d" % score
			lbl_wave.text = "Tekan TEMBAK untuk main lagi"
		return

	phase_timer -= delta
	if phase_timer <= 0.0:
		is_night = not is_night
		if is_night:
			day_num += 1
			boss_spawned = false
			spins_left = MAX_SPINS_PER_NIGHT
			buff_fire_lv = 0
			buff_turret_lv = 0
			buff_shield_lv = 0
			_sync_barn_secret_state()
		phase_timer = NIGHT_DURATION if is_night else DAY_DURATION
		_apply_phase_visuals()
		_save_game()

	if shoot_cooldown > 0.0:
		shoot_cooldown -= delta
	if action_cooldown > 0.0:
		action_cooldown -= delta
	if ui_cooldown > 0.0:
		ui_cooldown -= delta
	if hint_lock_timer > 0.0:
		hint_lock_timer -= delta

	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			is_reloading = false
			ammo = max_ammo

	player.rotation.y = yaw
	cam.rotation.x = pitch
	var forward = -player.global_transform.basis.z
	var right = player.global_transform.basis.x
	var vel = (forward * -move_vec.y + right * move_vec.x) * 6.2

	var prev_x = player.translation.x
	var prev_z = player.translation.z
	var next_x = clamp(prev_x + vel.x * delta, -12.5, 12.5)
	var next_z = clamp(prev_z + vel.z * delta, -21.2, 10.5)

	if (prev_z >= -13.5 and next_z < -13.5) or (prev_z <= -13.5 and next_z > -13.5):
		if abs(next_x) > 1.35:
			next_z = prev_z

	if next_z < -15.0:
		next_x = clamp(next_x, -3.4, 3.4)

	if (prev_z >= -17.6 and next_z < -17.6) or (prev_z <= -17.6 and next_z > -17.6):
		if abs(next_x) > 1.15:
			next_z = prev_z

	if next_z < -17.6:
		next_x = clamp(next_x, -3.2, 3.2)

	for obs in obstacles:
		if obs.has_point(Vector2(next_x, next_z)):
			if not obs.has_point(Vector2(prev_x, next_z)):
				next_x = prev_x
			elif not obs.has_point(Vector2(next_x, prev_z)):
				next_z = prev_z
			else:
				next_x = prev_x
				next_z = prev_z

	player.translation.x = next_x
	player.translation.z = next_z
	if shake_timer > 0.0:
		shake_timer -= delta
		player.translation.y = 1.65 + rand_range(-0.18, 0.18)
	else:
		player.translation.y = 1.65
	joy_knob_rect.rect_position = joy_knob_pos - Vector2(20, 20)

	var in_barn = (player.translation.z < -17.6 and abs(player.translation.x) <= 3.3)
	if in_barn:
		barn_heal_cd -= delta
		if barn_heal_cd <= 0.0 and farm_hp < max_farm_hp:
			farm_hp = min(max_farm_hp, farm_hp + 5)
			barn_heal_cd = 2.0

	gun_recoil = max(0.0, gun_recoil - delta * 0.95)
	gun_holder.translation.z = -0.45 + gun_recoil
	gun_holder.rotation_degrees.x = -35.0 if is_reloading else 0.0
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			muzzle_flash.visible = false

	var fire_gun_on = (not is_night and buff_fire_lv > 0)
	_tint_crow(gun_holder, Color(1.0, 0.38, 0.08) if fire_gun_on else Color(1.0, 1.0, 1.0), 0.85 if fire_gun_on else 0.0)

	if shield_dome:
		var shield_on = (not is_night and buff_shield_lv > 0)
		shield_dome.visible = shield_on
		if shield_on:
			shield_dome.rotation_degrees.y += 18.0 * delta

	var bob_offset = sin(OS.get_ticks_msec() * 0.005) * 0.05
	for p in plots:
		if p.state == 1:
			var base_rate = 0.08 if p.type == 0 else 0.06
			p.grow = min(1.0, p.grow + delta * base_rate * grow_speed_mult)
			if p.node:
				p.node.scale = Vector3.ONE * p.grow
			if p.grow >= 1.0:
				p.state = 2
		elif p.state == 2 and p.node:
			p.node.translation.y = p.pos.y + 0.30 + bob_offset
			p.node.rotation_degrees.y += 75.0 * delta

	if barn_secret_unlocked:
		for bp in barn_plots:
			if bp.state == 1:
				bp.grow = min(1.0, bp.grow + delta * 0.035)
				if bp.node:
					bp.node.scale = Vector3.ONE * bp.grow
				if bp.grow >= 1.0:
					bp.state = 2
			elif bp.state == 2 and bp.node:
				bp.node.translation.y = bp.pos.y + 0.30 + bob_offset
				bp.node.rotation_degrees.y += 75.0 * delta

	var is_swarm = (day_num >= 7 and not is_night and phase_timer < 110.0 and phase_timer > 45.0)
	var is_boss_day = (day_num == MAX_DAYS and not is_night and not is_endless_mode)

	var aimed_bp = _get_aimed_barn_plot()
	var aimed_p = _get_aimed_plot()
	var near_box = (aimed_bp == null and _is_near_mystery_box())

	if aimed_bp:
		aim_marker.visible = true
		aim_marker.translation = aimed_bp.pos + Vector3(0, 0.08, 0)
		lbl_action.text = "TANAM" if aimed_bp.state == 0 else ("TUNGGU" if aimed_bp.state == 1 else "PANEN")
	elif near_box:
		aim_marker.visible = false
		lbl_action.text = "SPIN (%d)" % SPIN_COST if is_night else "TERKUNCI"
	elif aimed_p:
		aim_marker.visible = true
		aim_marker.translation = aimed_p.pos + Vector3(0, 0.08, 0)
		lbl_action.text = "TANAM" if aimed_p.state == 0 else ("TUNGGU" if aimed_p.state == 1 else "PANEN")
	else:
		aim_marker.visible = false
		lbl_action.text = "TANAM"

	if hint_lock_timer <= 0.0:
		if aimed_bp:
			lbl_hint.text = "Tanam Kristal Ungu (250 Koin)" if aimed_bp.state == 0 else ("Kristal Tumbuh: %d%%" % int(aimed_bp.grow * 100) if aimed_bp.state == 1 else "Kristal Siap Panen (+250 Koin)!")
		elif near_box:
			lbl_hint.text = ("Peti Misteri: Spin %d/3 (250 Koin)" % spins_left) if is_night else "Peti Misteri hanya aktif saat Malam Hari!"
		elif aimed_p:
			lbl_hint.text = "Petak Dibidik" if aimed_p.state == 0 else ("Tumbuh: %d%%" % int(aimed_p.grow * 100) if aimed_p.state == 1 else ("Siap Panen! (BONUS 2x SWARM)" if is_swarm else "Siap Panen!"))
		elif is_boss_day and not boss_defeated:
			lbl_hint.text = "PERINGATAN BOSS: KALAHKAN RAJA GAGAK!"
		elif is_swarm:
			lbl_hint.text = "EVENT SERBUAN KAWANAN! Koin Panen 2x Lipat!"
		elif in_barn and barn_secret_unlocked:
			lbl_hint.text = "Ruang Rahasia Barn! Arahkan kursor ke Peti / Petak Ungu"
		else:
			lbl_hint.text = "Di Dalam Barn (HP Kebun Pulih)" if in_barn else "Arahkan titik kuning ke petak untuk menanam"

	if not is_night:
		if is_boss_day and not boss_spawned and not boss_defeated:
			_spawn_boss_crow()
		var max_active = 12 if is_swarm else min(8, 4 + wave_num)
		spawn_timer -= delta
		if spawn_timer <= 0.0 and crows.size() < max_active:
			_spawn_crow()
			spawn_timer = 0.9 if is_swarm else max(1.2, 3.6 - wave_num * 0.2)

	_update_turrets(delta)

	for i in range(crows.size() - 1, -1, -1):
		var c = crows[i]
		var is_boss = c.get("is_boss", false)
		c.phase += delta * (4.5 if is_boss else 7.5)
		var target = Vector3(0, 1.4 if is_boss else 0.75, -5.0)
		var dir = (target - c.node.translation).normalized()
		c.node.translation += dir * c.speed * delta
		c.node.translation.y += sin(c.phase) * (0.45 if is_boss else 0.8) * delta
		c.node.look_at(target, Vector3.UP)
		c.node.rotate_object_local(Vector3.UP, PI)
		var hit_dist = 2.4 if is_boss else 1.3
		if c.node.translation.distance_to(target) < hit_dist:
			var dmg_mult = 1.0 if buff_shield_lv == 0 else (0.5 if buff_shield_lv == 1 else (0.25 if buff_shield_lv == 2 else 0.1))
			if is_boss:
				farm_hp = max(0, farm_hp - max(1, int(25 * dmg_mult)))
				c.node.translation = Vector3(rand_range(-12.0, 12.0), 5.2, -16.0)
			else:
				farm_hp = max(0, farm_hp - max(1, int(10 * dmg_mult)))
				c.node.queue_free()
				crows.remove(i)
			if farm_hp <= 0:
				_set_state("GAMEOVER")

	if lbl_airstrike:
		lbl_airstrike.text = "BOM (%d)" % airstrike_charges
	if lbl_buffs:
		var active_list = []
		if buff_fire_lv > 0:
			active_list.append("API Lv.%d" % buff_fire_lv)
		if buff_turret_lv > 0:
			active_list.append("TURRET Lv.%d" % buff_turret_lv)
		if buff_shield_lv > 0:
			var spct = 50 if buff_shield_lv == 1 else (75 if buff_shield_lv == 2 else 90)
			active_list.append("PERISAI %d%%" % spct)
		var state_tag = "SIANG-AKTIF" if not is_night else "MALAM-SIAP"
		lbl_buffs.text = ("BUFF (%s): " % state_tag + ", ".join(active_list)) if active_list.size() > 0 else "BUFF: Tidak ada"

	var day_txt = ("Hari %d (Endless)" % day_num) if is_endless_mode else ("Hari %d/%d" % [day_num, MAX_DAYS])
	lbl_phase.text = ("%s | MALAM: %d dtk" if is_night else "%s | SIANG: %d dtk") % [day_txt, int(ceil(phase_timer))]
	lbl_status.text = "HP Kebun: %d/%d | Koin: %d | Skor: %d" % [farm_hp, max_farm_hp, coins, score]
	lbl_wave.text = "Wave: %d (%d/%d) | Panen: %d" % [wave_num, crows_killed_in_wave, crows_per_wave, crops_sold]
	lbl_ammo.text = "Peluru: RELOAD..." if is_reloading else "Peluru: %d/%d (DMG %d)" % [ammo, max_ammo, gun_damage]
