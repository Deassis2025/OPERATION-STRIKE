extends Node3D

const ARENA_LIMIT := 42.0
const PLAYER_SPEED := 7.0
const BOT_SPEED := 2.2

var player: CharacterBody3D
var camera: Camera3D
var bots: Array[CharacterBody3D] = []
var bot_health: Dictionary = {}
var yaw := 0.0
var pitch := -0.10
var move_axis := Vector2.ZERO
var move_actions: Dictionary = {"forward": false, "back": false, "left": false, "right": false}
var look_sensitivity := 0.006
var aiming := false
var health := 100
var ammo := 30
var reserve_ammo := 120
var fire_cooldown := 0.0
var jump_requested := false
var look_touch := -1
var move_touch := -1
var last_touch := Vector2.ZERO
var joystick_base: Panel
var joystick_knob: Panel
var hud_label: Label
var ammo_label: Label
var health_label: Label
var message_label: Label

func _ready() -> void:
	_build_world()
	_build_player()
	_spawn_bots()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	_update_camera()
	_update_hud()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var forward := Vector3(sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, sin(yaw))
	var direction := (right * move_axis.x + forward * move_axis.y).normalized()
	player.velocity.x = direction.x * PLAYER_SPEED
	player.velocity.z = direction.z * PLAYER_SPEED
	if jump_requested and player.is_on_floor():
		player.velocity.y = 8.0
	jump_requested = false
	if not player.is_on_floor():
		player.velocity.y -= 22.0 * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	player.position.x = clampf(player.position.x, -ARENA_LIMIT, ARENA_LIMIT)
	player.position.z = clampf(player.position.z, -ARENA_LIMIT, ARENA_LIMIT)
	# O operador acompanha a direcao da camera mesmo quando esta parado.
	player.rotation.y = yaw
	_update_bots(delta)

func _input(event: InputEvent) -> void:
	var screen_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < screen_size.x * 0.43 and event.position.y > screen_size.y * 0.40 and move_touch == -1:
				move_touch = event.index
				_update_virtual_joystick(event.position)
			elif event.position.x > screen_size.x * 0.42 and look_touch == -1:
				look_touch = event.index
				last_touch = event.position
		else:
			if event.index == move_touch:
				move_touch = -1
				move_axis = Vector2.ZERO
				if is_instance_valid(joystick_knob):
					joystick_knob.position = Vector2(43, 43)
			elif event.index == look_touch:
				look_touch = -1
	elif event is InputEventScreenDrag:
		if event.index == move_touch:
			_update_virtual_joystick(event.position)
		elif event.index == look_touch:
			var drag_delta: Vector2 = event.position - last_touch
			last_touch = event.position
			yaw -= drag_delta.x * look_sensitivity
			pitch = clampf(pitch - drag_delta.y * look_sensitivity * 0.67, -0.65, 0.35)

func _update_virtual_joystick(touch_position: Vector2) -> void:
	if not is_instance_valid(joystick_base) or not is_instance_valid(joystick_knob):
		return
	var center := joystick_base.get_global_rect().get_center()
	var offset := touch_position - center
	var limited := offset.limit_length(43.0)
	joystick_knob.position = Vector2(43, 43) + limited
	move_axis = Vector2(limited.x / 43.0, -limited.y / 43.0)

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.66)
	environment.ambient_light_energy = 0.8
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	_make_box("Chao", Vector3(0, -0.5, 0), Vector3(90, 1, 90), Color(0.22, 0.28, 0.23), true)
	for i in range(-3, 4):
		_make_box("Mureta", Vector3(i * 13.0, 0.7, -42), Vector3(8, 1.4, 1.2), Color(0.30, 0.34, 0.32), true)
		_make_box("Mureta", Vector3(i * 13.0, 0.7, 42), Vector3(8, 1.4, 1.2), Color(0.30, 0.34, 0.32), true)
		_make_box("Cobertura", Vector3(i * 13.0, 2.2, -42), Vector3(8.3, 0.18, 1.4), Color(0.12, 0.16, 0.15), false)
	for i in range(8):
		var x := -25.0 + float(i % 4) * 16.0
		var z := -19.0 + float(i / 4) * 38.0
		_make_box("Abrigo", Vector3(x, 1.4, z), Vector3(7, 2.8, 6), Color(0.34, 0.37, 0.33), true)
		_make_box("Teto", Vector3(x, 2.9, z), Vector3(7.3, 0.25, 6.3), Color(0.12, 0.16, 0.15), false)
	for i in range(12):
		var x := float((i % 4) - 2) * 9.0
		var z := float((i / 4) - 1) * 10.0
		_make_box("Caixa", Vector3(x, 0.65, z), Vector3(2.2, 1.3, 2.2), Color(0.39, 0.32, 0.22), true)

func _make_box(label: String, position_3d: Vector3, size_3d: Vector3, color: Color, solid: bool) -> void:
	var body := StaticBody3D.new() if solid else Node3D.new()
	body.name = label
	body.position = position_3d
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size_3d
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size_3d
		collision.shape = shape
		body.add_child(collision)
	add_child(body)

func _make_soldier(color: Color) -> Node3D:
	var root := Node3D.new()
	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.38
	capsule.height = 1.35
	torso.mesh = capsule
	torso.position.y = 1.0
	var uniform := StandardMaterial3D.new()
	uniform.albedo_color = color
	uniform.roughness = 0.95
	torso.material_override = uniform
	root.add_child(torso)

	# Pernas, botas e bracos para formar um soldado completo.
	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.16
		leg_mesh.height = 0.82
		leg.mesh = leg_mesh
		leg.position = Vector3(0.17 * side, 0.39, 0.0)
		leg.material_override = uniform
		root.add_child(leg)
		var boot := MeshInstance3D.new()
		var boot_mesh := BoxMesh.new()
		boot_mesh.size = Vector3(0.27, 0.16, 0.38)
		boot.mesh = boot_mesh
		boot.position = Vector3(0.17 * side, 0.10, -0.06)
		boot.material_override = uniform
		root.add_child(boot)
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.14
		arm_mesh.height = 0.82
		arm.mesh = arm_mesh
		arm.position = Vector3(0.40 * side, 1.25, -0.22)
		arm.rotation.z = deg_to_rad(25.0 * side)
		arm.material_override = uniform
		root.add_child(arm)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	head.mesh = sphere
	head.position.y = 1.82
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.55, 0.39, 0.29)
	head.material_override = skin
	root.add_child(head)
	var visor := MeshInstance3D.new()
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.30, 0.10, 0.055)
	visor.mesh = visor_mesh
	visor.position = Vector3(0, 1.84, -0.205)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.035, 0.07, 0.075)
	visor_mat.metallic = 0.35
	visor.material_override = visor_mat
	root.add_child(visor)
	var helmet := MeshInstance3D.new()
	var helmet_mesh := SphereMesh.new()
	helmet_mesh.radius = 0.25
	helmet_mesh.height = 0.25
	helmet.mesh = helmet_mesh
	helmet.position.y = 2.0
	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.12, 0.18, 0.15)
	helmet.material_override = helmet_mat
	root.add_child(helmet)
	var rifle := MeshInstance3D.new()
	var rifle_mesh := BoxMesh.new()
	rifle_mesh.size = Vector3(0.12, 0.13, 0.9)
	rifle.mesh = rifle_mesh
	rifle.position = Vector3(0.27, 1.22, -0.58)
	var rifle_mat := StandardMaterial3D.new()
	rifle_mat.albedo_color = Color(0.08, 0.09, 0.08)
	rifle.material_override = rifle_mat
	root.add_child(rifle)
	return root

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Operador"
	player.position = Vector3(0, 0.1, 25)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	player.add_child(_make_soldier(Color(0.18, 0.30, 0.25)))
	add_child(player)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72.0
	add_child(camera)

func _spawn_bots() -> void:
	for i in range(6):
		var bot := CharacterBody3D.new()
		bot.name = "Bot_%02d" % (i + 1)
		bot.position = Vector3(-25.0 + float(i % 3) * 25.0, 0.1, -20.0 - float(i / 3) * 12.0)
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.42
		capsule.height = 1.8
		shape.shape = capsule
		shape.position.y = 0.9
		bot.add_child(shape)
		bot.add_child(_make_soldier(Color(0.42, 0.17, 0.13)))
		add_child(bot)
		bots.append(bot)
		bot_health[bot.get_instance_id()] = 100

func _update_bots(delta: float) -> void:
	for bot in bots:
		if not is_instance_valid(bot):
			continue
		var toward := player.global_position - bot.global_position
		toward.y = 0.0
		if toward.length() > 7.0:
			var direction := toward.normalized()
			bot.velocity.x = direction.x * BOT_SPEED
			bot.velocity.z = direction.z * BOT_SPEED
			bot.move_and_slide()
			bot.look_at(Vector3(player.global_position.x, bot.global_position.y, player.global_position.z))
		else:
			bot.velocity.x = 0.0
			bot.velocity.z = 0.0
		if toward.length() < 12.0 and randf() < delta * 0.18:
			health = maxi(0, health - 2)
			if health == 0:
				message_label.text = "OPERADOR ELIMINADO · TOQUE REINICIAR"

func _update_camera() -> void:
	if not is_instance_valid(player):
		return
	var offset := Vector3(0, 2.7, 6.2).rotated(Vector3.UP, yaw)
	camera.global_position = player.global_position + offset
	var forward := Vector3(sin(yaw), pitch, -cos(yaw))
	camera.look_at(player.global_position + Vector3(0, 1.35, 0) + forward * 10.0, Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var title := _make_label("OPERATION STRIKE  •  TREINAMENTO", 18, Color(1.0, 0.75, 0.22))
	title.position = Vector2(22, 18)
	title.size = Vector2(450, 34)
	root.add_child(title)

	hud_label = _make_label("INIMIGOS: 6", 15, Color.WHITE)
	hud_label.position = Vector2(22, 56)
	hud_label.size = Vector2(250, 28)
	root.add_child(hud_label)
	health_label = _make_label("VIDA: 100", 15, Color(0.5, 1.0, 0.65))
	health_label.position = Vector2(22, 84)
	health_label.size = Vector2(200, 28)
	root.add_child(health_label)
	ammo_label = _make_label("30 / 120", 22, Color(1.0, 0.78, 0.25))
	ammo_label.anchor_left = 1.0
	ammo_label.anchor_right = 1.0
	ammo_label.offset_left = -180
	ammo_label.offset_right = -20
	ammo_label.offset_top = -70
	ammo_label.offset_bottom = -35
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(ammo_label)
	message_label = _make_label("ELIMINE OS BOTS", 17, Color.WHITE)
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.offset_left = -160
	message_label.offset_right = 160
	message_label.offset_top = 35
	message_label.offset_bottom = 70
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(message_label)

	var controls_hint := _make_label("JOYSTICK ESQUERDO: MOVIMENTO  •  ARRASTE À DIREITA: OLHAR", 11, Color(0.86, 0.9, 0.9))
	controls_hint.anchor_top = 1.0
	controls_hint.anchor_bottom = 1.0
	controls_hint.offset_left = 18
	controls_hint.offset_top = -28
	controls_hint.offset_right = 520
	controls_hint.offset_bottom = -8
	root.add_child(controls_hint)

	_build_virtual_joystick(root)
	_add_button(root, "ATIRAR", Vector2(-130, -115), Vector2(110, 90), "fire")
	_add_button(root, "RECARREGAR", Vector2(-145, -45), Vector2(125, 42), "reload")
	_add_button(root, "PULAR", Vector2(-260, -65), Vector2(95, 48), "jump")
	_add_button(root, "MIRA", Vector2(-130, -220), Vector2(100, 54), "aim")
	_add_button(root, "SENS -", Vector2(-250, -220), Vector2(82, 42), "sens_down")
	_add_button(root, "SENS +", Vector2(-160, -270), Vector2(82, 42), "sens_up")

func _build_virtual_joystick(parent: Control) -> void:
	joystick_base = Panel.new()
	joystick_base.anchor_top = 1.0
	joystick_base.anchor_bottom = 1.0
	joystick_base.offset_left = 34
	joystick_base.offset_right = 184
	joystick_base.offset_top = -194
	joystick_base.offset_bottom = -44
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.04, 0.08, 0.09, 0.48)
	base_style.border_color = Color(0.85, 0.72, 0.42, 0.75)
	base_style.set_border_width_all(3)
	base_style.set_corner_radius_all(75)
	joystick_base.add_theme_stylebox_override("panel", base_style)
	parent.add_child(joystick_base)

	joystick_knob = Panel.new()
	joystick_knob.position = Vector2(43, 43)
	joystick_knob.size = Vector2(64, 64)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.72, 0.59, 0.34, 0.82)
	knob_style.border_color = Color(1.0, 0.86, 0.55, 0.95)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(32)
	joystick_knob.add_theme_stylebox_override("panel", knob_style)
	joystick_base.add_child(joystick_knob)

func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func _add_button(parent: Control, text_value: String, offset: Vector2, button_size: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = text_value
	button.size = button_size
	button.anchor_left = 1.0 if offset.x < 0 else 0.0
	button.anchor_right = 1.0 if offset.x < 0 else 0.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	if offset.x < 0:
		button.offset_left = offset.x
		button.offset_right = offset.x + button_size.x
	else:
		button.offset_left = offset.x
		button.offset_right = offset.x + button_size.x
	button.offset_top = offset.y
	button.offset_bottom = offset.y + button_size.y
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color(0.08, 0.13, 0.15, 0.88)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.55, 0.34, 0.07, 0.95)))
	parent.add_child(button)
	if action in ["forward", "back", "left", "right"]:
		button.button_down.connect(func(): _set_move(action, true))
		button.button_up.connect(func(): _set_move(action, false))
	elif action == "fire":
		button.pressed.connect(_shoot)
	elif action == "reload":
		button.pressed.connect(_reload)
	elif action == "jump":
		button.pressed.connect(_jump)
	elif action == "aim":
		button.toggled.connect(_set_aim)
		button.toggle_mode = true
	elif action == "sens_down":
		button.pressed.connect(func(): _change_sensitivity(-0.001))
	elif action == "sens_up":
		button.pressed.connect(func(): _change_sensitivity(0.001))

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.88, 0.65, 0.22, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	return style

func _set_move(action: String, pressed: bool) -> void:
	move_actions[action] = pressed
	move_axis.x = float(move_actions["right"]) - float(move_actions["left"])
	move_axis.y = float(move_actions["forward"]) - float(move_actions["back"])

func _set_aim(enabled: bool) -> void:
	aiming = enabled
	camera.fov = 48.0 if aiming else 72.0

func _change_sensitivity(amount: float) -> void:
	look_sensitivity = clampf(look_sensitivity + amount, 0.002, 0.015)
	message_label.text = "SENSIBILIDADE: %.3f" % look_sensitivity

func _shoot() -> void:
	if ammo <= 0:
		message_label.text = "SEM MUNIÇÃO · RECARREGUE"
		return
	if fire_cooldown > 0.0:
		return
	ammo -= 1
	fire_cooldown = 0.16
	var from := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 65.0)
	query.exclude = [player.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		for bot in bots:
			if is_instance_valid(bot) and (result.collider == bot or bot.is_ancestor_of(result.collider)):
				var key := bot.get_instance_id()
				bot_health[key] = int(bot_health.get(key, 100)) - 34
				if int(bot_health[key]) <= 0:
					bots.erase(bot)
					bot.queue_free()
					message_label.text = "ALVO ELIMINADO"
				else:
					message_label.text = "ALVO ATINGIDO"
				break

func _reload() -> void:
	if ammo >= 30 or reserve_ammo <= 0:
		return
	var amount := mini(30 - ammo, reserve_ammo)
	ammo += amount
	reserve_ammo -= amount
	message_label.text = "RECARGADO"

func _jump() -> void:
	jump_requested = true

func _update_hud() -> void:
	if is_instance_valid(hud_label):
		hud_label.text = "INIMIGOS: %d" % bots.size()
		health_label.text = "VIDA: %d" % health
		ammo_label.text = "%d / %d" % [ammo, reserve_ammo]
