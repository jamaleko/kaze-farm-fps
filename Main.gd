extends SceneTree

var root_node: Spatial
var player: Spatial
var cam: Camera
var gun_holder: Spatial
var muzzle_flash: MeshInstance
var plots = []
var crows = []

var yaw = 0.0
var pitch = 0.0
var move_vec = Vector2.ZERO
var joy_touch_idx = -1
var look_touch_idx = -1
var joy_center = Vector2(120, 360)

var score = 0
var crops_sold = 0
var farm_hp = 100
var selected_seed = 0 # 0: Carrot, 1: Tomato
var spawn_timer = 2.0
var gun_recoil = 0.0
var flash_timer = 0.0
var game_over = false

var lbl_status: Label
var lbl_hint: Label
var btn_action: Button
var btn_seed: Button
var sfx_shoot: AudioStreamPlayer
var sfx_hit: AudioStreamPlayer
var sfx_plant: AudioStreamPlayer

var res_barn = load("res://assets/Barn.glb")
var res_fence = load("res://assets/Fence.glb")
var res_revolver = load("res://assets/Revolver.glb")
var res_crow = load("res://assets/Crow.glb")
var res_carrot = load("res://assets/Carrot.glb")
var res_tomato = load("res://assets/Tomato.glb")

func _init():
	root_node = Spatial.new()
	get_root().add_child(root_node)
	_setup_audio()
	_setup_world()
	_setup_player()
	_setup_ui()

func _setup_audio():
	sfx_shoot = AudioStreamPlayer.new()
	sfx_shoot.stream = load("res://shoot.wav")
	root_node.add_child(sfx_shoot)
	sfx_hit = AudioStreamPlayer.new()
	sfx_hit.stream = load("res://crow_hit.wav")
	root_node.add_child(sfx_hit)
	sfx_plant = AudioStreamPlayer.new()
	sfx_plant.stream = load("res://plant.wav")
	root_node.add_child(sfx_plant)

func _add_glb(packed, parent, pos, rot_deg = Vector3.ZERO, scl = Vector3.ONE):
	if not packed:
		return null
	var inst = packed.instance()
	inst.translation = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)
	return inst
func _setup_world():
	var light = DirectionalLight.new()
	light.rotation_degrees = Vector3(-55, 35, 0)
	light.shadow_enabled = false
	root_node.add_child(light)

	var ground = MeshInstance.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var mat = SpatialMaterial.new()
	mat.albedo_color = Color(0.26, 0.62, 0.24)
	ground.material_override = mat
	root_node.add_child(ground)

	_add_glb(res_barn, root_node, Vector3(0, 0, -18), Vector3(0, 0, 0), Vector3(1.6, 1.6, 1.6))
	for i in range(-4, 5):
		_add_glb(res_fence, root_node, Vector3(i * 3.2, 0, -12), Vector3.ZERO, Vector3(1.2, 1.2, 1.2))
		_add_glb(res_fence, root_node, Vector3(i * 3.2, 0, 12), Vector3.ZERO, Vector3(1.2, 1.2, 1.2))

	var soil_mat = SpatialMaterial.new()
	soil_mat.albedo_color = Color(0.36, 0.22, 0.12)
	for r in range(2):
		for c in range(3):
			var p_pos = Vector3((c - 1) * 3.5, 0.05, -3.5 - r * 3.5)
			var box = MeshInstance.new()
			var cm = CubeMesh.new()
			cm.size = Vector3(2.2, 0.1, 2.2)
			box.mesh = cm
			box.material_override = soil_mat
			box.translation = p_pos
			root_node.add_child(box)
			plots.append({"pos": p_pos, "state": 0, "grow": 0.0, "type": 0, "node": null})

func _setup_player():
	player = Spatial.new()
	player.translation = Vector3(0, 1.6, 4)
	root_node.add_child(player)
	cam = Camera.new()
	cam.current = true
	cam.far = 70.0
	player.add_child(cam)

	gun_holder = Spatial.new()
	gun_holder.translation = Vector3(0.32, -0.26, -0.55)
	cam.add_child(gun_holder)
	_add_glb(res_revolver, gun_holder, Vector3.ZERO, Vector3(0, 180, 0), Vector3(0.22, 0.22, 0.22))

	muzzle_flash = MeshInstance.new()
	var sm = SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	muzzle_flash.mesh = sm
	var fmat = SpatialMaterial.new()
	fmat.flags_unshaded = true
	fmat.albedo_color = Color(1.0, 0.85, 0.2)
	muzzle_flash.material_override = fmat
	muzzle_flash.translation = Vector3(0, 0.06, -0.35)
	muzzle_flash.visible = false
	gun_holder.add_child(muzzle_flash)

func _setup_ui():
	var cl = CanvasLayer.new()
	root_node.add_child(cl)

	lbl_status = Label.new()
	lbl_status.rect_position = Vector2(16, 12)
	cl.add_child(lbl_status)

	lbl_hint = Label.new()
	lbl_hint.rect_position = Vector2(330, 430)
	cl.add_child(lbl_hint)

	var cross = ColorRect.new()
	cross.rect_size = Vector2(6, 6)
	cross.rect_position = Vector2(424, 237)
	cross.color = Color(1, 1, 0.2, 0.9)
	cl.add_child(cross)

	var joy_bg = ColorRect.new()
	joy_bg.rect_size = Vector2(110, 110)
	joy_bg.rect_position = joy_center - Vector2(55, 55)
	joy_bg.color = Color(1, 1, 1, 0.2)
	cl.add_child(joy_bg)

	var btn_shoot = Button.new()
	btn_shoot.text = "TEMBAK"
	btn_shoot.rect_position = Vector2(700, 330)
	btn_shoot.rect_size = Vector2(130, 75)
	btn_shoot.connect("pressed", self, "_on_shoot")
	cl.add_child(btn_shoot)

	btn_action = Button.new()
	btn_action.text = "TANAM"
	btn_action.rect_position = Vector2(560, 345)
	btn_action.rect_size = Vector2(125, 60)
	btn_action.connect("pressed", self, "_on_farm_action")
	cl.add_child(btn_action)

	btn_seed = Button.new()
	btn_seed.text = "BIBIT: WORTEL"
	btn_seed.rect_position = Vector2(680, 15)
	btn_seed.rect_size = Vector2(155, 42)
	btn_seed.connect("pressed", self, "_on_switch_seed")
	cl.add_child(btn_seed)

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < 300 and joy_touch_idx == -1:
				joy_touch_idx = event.index
			elif event.position.x >= 300 and event.position.x < 680 and look_touch_idx == -1:
				look_touch_idx = event.index
		else:
			if event.index == joy_touch_idx:
				joy_touch_idx = -1
				move_vec = Vector2.ZERO
			elif event.index == look_touch_idx:
				look_touch_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_touch_idx:
			var diff = (event.position - joy_center) / 50.0
			move_vec = diff.clamped(1.0)
		elif event.index == look_touch_idx:
			yaw -= event.relative.x * 0.005
			pitch = clamp(pitch - event.relative.y * 0.005, -1.1, 1.1)

func _on_switch_seed():
	selected_seed = 1 - selected_seed
	btn_seed.text = "BIBIT: WORTEL" if selected_seed == 0 else "BIBIT: TOMAT"

func _on_shoot():
	if game_over:
		get_root().get_tree().reload_current_scene()
		return
	sfx_shoot.play()
	gun_recoil = 0.14
	flash_timer = 0.06
	muzzle_flash.visible = true

	var ray_orig = cam.global_transform.origin
	var ray_dir = -cam.global_transform.basis.z
	var best_idx = -1
	var best_dist = 45.0
	for i in range(crows.size()):
		var c_pos = crows[i].node.global_transform.origin
		var to_c = c_pos - ray_orig
		var proj = to_c.dot(ray_dir)
		if proj > 0 and proj < best_dist:
			var perp = (to_c - ray_dir * proj).length()
			if perp < 1.25:
				best_dist = proj
				best_idx = i
	if best_idx != -1:
		sfx_hit.play()
		crows[best_idx].node.queue_free()
		crows.remove(best_idx)
		score += 10

func _get_nearest_plot():
	var best = null
	var min_d = 3.2
	for p in plots:
		var d = Vector2(player.translation.x - p.pos.x, player.translation.z - p.pos.z).length()
		if d < min_d:
			min_d = d
			best = p
	return best

func _on_farm_action():
	var p = _get_nearest_plot()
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
		crops_sold += 1
		score += 25
		sfx_plant.play()

func _spawn_crow():
	var side = -14.0 if randf() < 0.5 else 14.0
	var pos = Vector3(side, rand_range(2.2, 4.5), rand_range(-10.0, 2.0))
	var c_node = _add_glb(res_crow, root_node, pos, Vector3.ZERO, Vector3(0.7, 0.7, 0.7))
	if c_node:
		crows.append({"node": c_node, "phase": randf() * 6.28})

func _idle(delta):
	if game_over:
		lbl_status.text = "GAME OVER! Kebun Hancur | Skor: %d (Tekan TEMBAK untuk ulang)" % score
		return false

	player.rotation.y = yaw
	cam.rotation.x = pitch
	var forward = -player.global_transform.basis.z
	var right = player.global_transform.basis.x
	var vel = (forward * -move_vec.y + right * move_vec.x) * 6.0
	player.translation.x = clamp(player.translation.x + vel.x * delta, -11.0, 11.0)
	player.translation.z = clamp(player.translation.z + vel.z * delta, -10.0, 10.0)

	gun_recoil = max(0.0, gun_recoil - delta * 0.9)
	gun_holder.translation.z = -0.55 + gun_recoil
	if flash_timer > 0:
		flash_timer -= delta
		if flash_timer <= 0:
			muzzle_flash.visible = false

	for p in plots:
		if p.state == 1:
			p.grow = min(1.0, p.grow + delta * 0.12)
			if p.node:
				p.node.scale = Vector3.ONE * p.grow
			if p.grow >= 1.0:
				p.state = 2

	var near_p = _get_nearest_plot()
	if near_p:
		if near_p.state == 0:
			lbl_hint.text = "Dekat Petak: Tekan TANAM"
			btn_action.text = "TANAM"
		elif near_p.state == 1:
			lbl_hint.text = "Tumbuh: %d%%" % int(near_p.grow * 100)
			btn_action.text = "TUNGGU"
		else:
			lbl_hint.text = "Siap Panen! Tekan PANEN"
			btn_action.text = "PANEN"
	else:
		lbl_hint.text = "Geser kiri: Jalan | Geser tengah: Kamera"

	spawn_timer -= delta
	if spawn_timer <= 0.0 and crows.size() < 6:
		_spawn_crow()
		spawn_timer = max(1.4, 3.8 - score * 0.01)

	for i in range(crows.size() - 1, -1, -1):
		var c = crows[i]
		c.phase += delta * 6.0
		var target = Vector3(0, 0.8, -5.0)
		var dir = (target - c.node.translation).normalized()
		c.node.translation += dir * 2.4 * delta
		c.node.translation.y += sin(c.phase) * 0.8 * delta
		c.node.look_at(target, Vector3.UP)
		c.node.rotate_object_local(Vector3.UP, PI)
		if c.node.translation.distance_to(target) < 1.3:
			farm_hp -= 10
			c.node.queue_free()
			crows.remove(i)
			if farm_hp <= 0:
				game_over = true

	lbl_status.text = "HP Kebun: %d | Skor: %d | Panen: %d" % [farm_hp, score, crops_sold]
	return false
