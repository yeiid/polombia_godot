class_name PlayerController
extends CharacterBody3D
## Controlador principal del jugador de Polombia: Un Pueblo Viviente.
## Controles limpios (sin funciones innecesarias):
## - Movimiento 360° [WASD] + Correr [SHIFT] + Saltar [ESPACIO]
## - Disparo/Escáner [CLIC IZQ] (semiautomático y ráfaga automática para Subfusil) + Recarga [R]
## - Armas/Herramientas contextuales por mundo [1]-[4]
## - Poses del personaje [F] Firme por la Patria, [G] Discurso, [Z] Victoria, [X] Yo No Fui
## - Interacción [E] + Cámara Amplia/Hombro [C] + Órbita con [CLIC DER] (o arrastrar) + Zoom rueda

const WALK_SPEED: float = 5.4
const SPRINT_SPEED: float = 8.1
const JUMP_VELOCITY: float = 9.4
const GRAVITY: float = 22.0
const INTERACT_RANGE: float = 4.6
const FLASH_CONE_COS: float = 0.86

@export var character_override: CharacterData = null
@export var mouse_sensitivity: float = 0.0055

@onready var model_container: Node3D = $ModelContainer
@onready var visual_rig: CharacterVisualRig = $ModelContainer/CharacterVisualRig
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var muzzle: Marker3D = $ModelContainer/Muzzle
@onready var flash_light: OmniLight3D = $ModelContainer/FlashLight

var spawn_position: Vector3 = Vector3.ZERO
var current_state: int = CharacterVisualRig.RigAnimState.IDLE

var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.22
var _zoom_offset: float = 0.0
var _orbit_dragging: bool = false
var _fire_held: bool = false

var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_duration: float = 1.0
var _action_anim_timer: float = 0.0
var _pose_timer: float = 0.0
var _flash_fx_timer: float = 0.0
var _was_on_floor: bool = true
var _last_move_dir: Vector3 = Vector3.ZERO
var _nearest_interactable: Node3D = null

var _touch_move: Vector2 = Vector2.ZERO
var _touch_sprint: bool = false
var _touch_fire_held: bool = false
var _touch_jump_queued: bool = false


func _ready() -> void:
	add_to_group("player")
	spawn_position = global_position
	GameManager.character_changed.connect(_on_character_changed)
	_apply_active_character()
	_apply_camera_transform(true)


func set_touch_move(vec: Vector2, is_sprinting: bool) -> void:
	_touch_move = vec.limit_length(1.0)
	_touch_sprint = is_sprinting and _touch_move.length() > 0.2


func add_camera_look_delta(delta_px: Vector2) -> void:
	_cam_yaw -= delta_px.x * mouse_sensitivity * 0.85
	_cam_pitch = clampf(_cam_pitch - delta_px.y * mouse_sensitivity * 0.72, -0.98, 0.14)


func set_touch_fire(pressed: bool) -> void:
	_touch_fire_held = pressed
	if pressed and not get_tree().paused and not MapManager.is_transitioning():
		trigger_fire()


func trigger_touch_jump() -> void:
	if not get_tree().paused and not MapManager.is_transitioning():
		_touch_jump_queued = true


func trigger_touch_interact() -> void:
	if not get_tree().paused and not MapManager.is_transitioning():
		_trigger_interact()


func trigger_touch_reload() -> void:
	if not get_tree().paused and not MapManager.is_transitioning():
		start_reload()


func _apply_active_character() -> void:
	var data: CharacterData = character_override if character_override != null else GameManager.get_selected_character()
	if visual_rig != null:
		visual_rig.apply_character(data)


func _on_character_changed(data: CharacterData) -> void:
	if character_override == null and visual_rig != null:
		visual_rig.apply_character(data)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or MapManager.is_transitioning():
		_orbit_dragging = false
		_fire_held = false
		_touch_fire_held = false
		return

	if event is InputEventMouse:
		var me: InputEventMouse = event as InputEventMouse
		if me.device == InputEvent.DEVICE_ID_EMULATION:
			return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_fire_held = mb.pressed
			if mb.pressed:
				trigger_fire()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_offset = clampf(_zoom_offset - 0.55, -1.6, 4.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_offset = clampf(_zoom_offset + 0.55, -1.6, 4.2)
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * mouse_sensitivity
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * mouse_sensitivity * 0.85, -0.98, 0.14)


func _physics_process(delta: float) -> void:
	if MapManager.is_transitioning():
		return
	_handle_action_inputs()
	_update_timers(delta)
	_handle_auto_fire()
	_process_movement(delta)
	_apply_camera_transform(false)
	_update_nearest_interactable()
	_update_visual_rig(delta)


func _handle_action_inputs() -> void:
	if Input.is_action_just_pressed("ammo_1"):
		_select_slot(0)
	elif Input.is_action_just_pressed("ammo_2"):
		_select_slot(1)
	elif Input.is_action_just_pressed("ammo_3"):
		_select_slot(2)
	elif Input.is_action_just_pressed("ammo_4"):
		_select_slot(3)

	if Input.is_action_just_pressed("reload"):
		start_reload()

	if Input.is_action_just_pressed("camera_mode"):
		var mode: String = GameManager.cycle_camera_mode()
		var labels: Dictionary = {"far": "Amplia", "shoulder": "Hombro"}
		GameManager.post_feedback("Cámara: %s" % str(labels.get(mode, mode)), 1.4)

	if Input.is_action_just_pressed("interact"):
		_trigger_interact()

	for pose_entry: Dictionary in GameManager.POSE_CATALOG:
		var action_name: String = str(pose_entry.get("action", ""))
		if action_name != "" and Input.is_action_just_pressed(action_name):
			trigger_pose(str(pose_entry.get("id", "")))
			break


func _select_slot(slot_idx: int) -> void:
	_reload_timer = 0.0
	GameManager.select_weapon_slot(slot_idx)


func trigger_pose(pose_id: String) -> void:
	var info: Dictionary = GameManager.get_pose_info(pose_id)
	if info.is_empty():
		return
	_pose_timer = float(info.get("duration", 2.2))
	_action_anim_timer = 0.0
	if visual_rig != null:
		visual_rig.play_pose(pose_id, info)
	GameManager.notify_pose_performed(pose_id, global_position)
	GameManager.post_feedback("Pose: %s" % str(info.get("name", pose_id)), 1.8)


func _cancel_pose() -> void:
	if _pose_timer > 0.0:
		_pose_timer = 0.0
		if visual_rig != null:
			visual_rig.stop_pose()


func _handle_auto_fire() -> void:
	if (not _fire_held and not _touch_fire_held) or _fire_cooldown > 0.0 or GameManager.is_reloading:
		return
	var cfg: Dictionary = GameManager.get_ammo_config()
	if bool(cfg.get("autoFire", false)):
		trigger_fire()


func _update_timers(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)

	if _pose_timer > 0.0:
		_pose_timer = maxf(0.0, _pose_timer - delta)
		if _pose_timer == 0.0 and visual_rig != null:
			visual_rig.stop_pose()

	if _flash_fx_timer > 0.0:
		_flash_fx_timer = maxf(0.0, _flash_fx_timer - delta)
		if flash_light != null:
			flash_light.light_energy = 12.0 * (_flash_fx_timer / 0.16)
	elif flash_light != null and flash_light.light_energy > 0.0:
		flash_light.light_energy = 0.0

	if _reload_timer > 0.0:
		_reload_timer = maxf(0.0, _reload_timer - delta)
		var progress: float = 1.0 - (_reload_timer / maxf(0.01, _reload_duration))
		if _reload_timer <= 0.0:
			GameManager.finish_reload(GameManager.active_ammo)
		else:
			GameManager.set_reload_state(true, progress)


func _process_movement(delta: float) -> void:
	var kb_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var input_vec: Vector2 = kb_vec if kb_vec.length_squared() >= _touch_move.length_squared() else _touch_move
	var sprinting: bool = Input.is_action_pressed("sprint") or _touch_sprint
	var base_speed: float = (SPRINT_SPEED if sprinting else WALK_SPEED) * GameManager.speed_multiplier

	var cam_basis: Basis = Basis(Vector3.UP, _cam_yaw)
	_last_move_dir = Vector3.ZERO

	if input_vec.length() > 0.05:
		_cancel_pose()
		_last_move_dir = (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
		velocity.x = _last_move_dir.x * base_speed
		velocity.z = _last_move_dir.z * base_speed
		var target_yaw: float = atan2(-_last_move_dir.x, -_last_move_dir.z)
		model_container.rotation.y = lerp_angle(model_container.rotation.y, target_yaw, 0.24)
	else:
		velocity.x = move_toward(velocity.x, 0.0, base_speed * 11.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, base_speed * 11.0 * delta)

	var jump_pressed: bool = Input.is_action_just_pressed("jump") or _touch_jump_queued
	_touch_jump_queued = false
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump_pressed:
		_cancel_pose()
		velocity.y = JUMP_VELOCITY * GameManager.jump_multiplier

	move_and_slide()

	var grounded_now: bool = is_on_floor()
	if grounded_now and not _was_on_floor and visual_rig != null:
		visual_rig.trigger_landing_feedback()
	_was_on_floor = grounded_now

	if global_position.y < -8.0:
		global_position = spawn_position + Vector3(0.0, 0.5, 0.0)
		velocity = Vector3.ZERO
		GameManager.post_feedback("Reubicado en el punto de inicio", 1.8)


func _apply_camera_transform(instant: bool) -> void:
	var mode: String = GameManager.camera_mode
	var shoulder_x: float = 0.0
	var pivot_y: float = 1.65
	var arm_len: float = 7.2 + _zoom_offset
	var pitch: float = _cam_pitch

	if mode == "shoulder":
		shoulder_x = 0.92
		pivot_y = 1.58
		arm_len = 4.4 + _zoom_offset * 0.55

	var target_pivot_pos: Vector3 = Vector3(shoulder_x, pivot_y, 0.0)
	if instant:
		camera_pivot.position = target_pivot_pos
		camera_pivot.rotation = Vector3(pitch, _cam_yaw, 0.0)
		spring_arm.spring_length = arm_len
	else:
		camera_pivot.position = camera_pivot.position.lerp(target_pivot_pos, 0.22)
		camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, _cam_yaw, 0.28)
		camera_pivot.rotation.x = lerpf(camera_pivot.rotation.x, pitch, 0.28)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, arm_len, 0.22)


func _compute_aim_direction(origin: Vector3, max_range: float) -> Vector3:
	var cam_origin: Vector3 = camera.global_position
	var cam_fwd: Vector3 = -camera.global_transform.basis.z.normalized()
	var target_point: Vector3 = cam_origin + cam_fwd * max_range

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			cam_origin,
			target_point,
			1 | 4 # World (1) + CombatTargets (4)
		)
		query.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"] as Vector3
			if cam_origin.distance_to(hit_pos) > 1.6:
				target_point = hit_pos

	var dir: Vector3 = target_point - origin
	if dir.length_squared() < 0.01:
		return cam_fwd
	return dir.normalized()


func trigger_fire() -> void:
	if _fire_cooldown > 0.0 or GameManager.is_reloading:
		return

	_cancel_pose()
	var ammo_id: String = GameManager.active_ammo
	var cfg: Dictionary = GameManager.get_ammo_config(ammo_id)
	if int(GameManager.magazine.get(ammo_id, 0)) <= 0:
		start_reload()
		return

	if not GameManager.consume_shot(ammo_id):
		return

	_fire_cooldown = float(cfg.get("cooldown", 0.3))
	var max_range: float = float(cfg.get("range", 40.0))
	var origin: Vector3 = muzzle.global_position if muzzle != null else global_position + Vector3(0.0, 1.35, 0.0)
	var aim_dir: Vector3 = _compute_aim_direction(origin, max_range)
	model_container.rotation.y = atan2(-aim_dir.x, -aim_dir.z)

	_action_anim_timer = 0.26
	_flash_fx_timer = 0.16
	if flash_light != null:
		flash_light.light_color = Color.html(str(cfg.get("color", "#facc15")))
	if visual_rig != null:
		visual_rig.trigger_action_feedback()

	var is_raycast: bool = bool(cfg.get("isRaycast", false))
	if is_raycast:
		_fire_flash_cone(origin, aim_dir, cfg)
	else:
		_spawn_weapon_burst(origin, aim_dir, cfg)


func _fire_flash_cone(origin: Vector3, aim_dir: Vector3, cfg: Dictionary) -> void:
	var max_range: float = float(cfg.get("range", 24.0))
	var dmg: int = int(cfg.get("damage", 1))
	var hit_anything: bool = false

	for node: Node in get_tree().get_nodes_in_group("combat_targets"):
		if node is Node3D and node.has_method("apply_hit"):
			var t_node: Node3D = node as Node3D
			var to_target: Vector3 = (t_node.global_position + Vector3(0.0, 1.0, 0.0)) - origin
			var dist: float = to_target.length()
			if dist > max_range or dist < 0.05:
				continue
			if to_target.normalized().dot(aim_dir) >= FLASH_CONE_COS:
				var res: Dictionary = t_node.call("apply_hit", dmg, "flash", true)
				if bool(res.get("hit", false)):
					hit_anything = true

	for mine_node: Node in get_tree().get_nodes_in_group("landmines"):
		if mine_node is Node3D and mine_node.has_method("scan_with_flash"):
			var m_node: Node3D = mine_node as Node3D
			var to_mine: Vector3 = m_node.global_position - origin
			if to_mine.length() <= max_range * 0.75 and to_mine.normalized().dot(aim_dir) >= FLASH_CONE_COS - 0.12:
				m_node.call("scan_with_flash")
				hit_anything = true

	for inter_node: Node in get_tree().get_nodes_in_group("interactables"):
		if inter_node is Node3D and inter_node.has_method("capture_with_flash"):
			var i_node: Node3D = inter_node as Node3D
			var to_item: Vector3 = (i_node.global_position + Vector3(0.0, 0.7, 0.0)) - origin
			if to_item.length() <= max_range * 0.7 and to_item.normalized().dot(aim_dir) >= FLASH_CONE_COS:
				if bool(i_node.call("capture_with_flash")):
					hit_anything = true

	if not hit_anything:
		GameManager.post_feedback("Cámara-Escáner disparada — apunta a minas, flora, evidencias u ocultos", 1.5)


func _spawn_weapon_burst(origin: Vector3, aim_dir: Vector3, cfg: Dictionary) -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return

	var pellets: int = maxi(1, int(cfg.get("pellets", 1)))
	var spread: float = float(cfg.get("spread", 0.0))
	var ammo_id: String = str(cfg.get("id", "pistola"))
	var dmg: int = int(cfg.get("damage", 2))
	var spd: float = float(cfg.get("projectileSpeed", 36.0))
	var rng: float = float(cfg.get("range", 40.0))
	var splash: float = float(cfg.get("splashRadius", 0.0))
	var col: Color = Color.html(str(cfg.get("color", "#f59e0b")))

	for i: int in range(pellets):
		var shot_dir: Vector3 = aim_dir
		if spread > 0.0:
			var yaw_jitter: float = randf_range(-spread, spread)
			var pitch_jitter: float = randf_range(-spread * 0.65, spread * 0.65)
			shot_dir = (aim_dir + Vector3(yaw_jitter, pitch_jitter, randf_range(-spread * 0.4, spread * 0.4))).normalized()

		var proj: PolombiaProjectile = PolombiaProjectile.new()
		root.add_child(proj)
		proj.global_position = origin
		proj.configure(ammo_id, shot_dir, dmg, spd, rng, splash, col, false)


func start_reload() -> void:
	if GameManager.is_reloading:
		return
	var ammo_id: String = GameManager.active_ammo
	var cfg: Dictionary = GameManager.get_ammo_config(ammo_id)
	var mag_size: int = int(cfg.get("magazineSize", 6))
	if int(GameManager.magazine.get(ammo_id, 0)) >= mag_size:
		GameManager.post_feedback("%s: cargador lleno" % str(cfg.get("name", ammo_id)), 1.2)
		return
	var infinite_res: bool = bool(cfg.get("infiniteReserve", false))
	if not infinite_res and int(GameManager.ammo_reserve.get(ammo_id, 0)) <= 0:
		GameManager.post_feedback("Sin munición de %s — busca cajas en los pasillos" % str(cfg.get("name", ammo_id)), 1.8)
		return

	_reload_duration = maxf(0.25, float(cfg.get("reloadTime", 1.0)) * GameManager.reload_multiplier)
	_reload_timer = _reload_duration
	GameManager.set_reload_state(true, 0.0)
	GameManager.post_feedback("Recargando %s..." % str(cfg.get("name", ammo_id)), _reload_duration)


func _update_nearest_interactable() -> void:
	var best_node: Node3D = null
	var best_dist: float = INTERACT_RANGE
	var best_prompt: String = ""

	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if not (node is Node3D) or not node.has_method("get_interact_prompt"):
			continue
		var n3d: Node3D = node as Node3D
		var prompt: String = str(n3d.call("get_interact_prompt"))
		if prompt == "":
			continue
		var dist: float = global_position.distance_to(n3d.global_position)
		if dist < best_dist:
			best_dist = dist
			best_node = n3d
			best_prompt = prompt

	_nearest_interactable = best_node
	GameManager.set_interact_prompt(best_prompt)


func _trigger_interact() -> void:
	if _nearest_interactable != null and _nearest_interactable.has_method("interact"):
		_cancel_pose()
		_action_anim_timer = 0.3
		if visual_rig != null:
			visual_rig.trigger_action_feedback()
		_nearest_interactable.call("interact", self)


func _update_visual_rig(delta: float) -> void:
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var desired: int = CharacterVisualRig.RigAnimState.IDLE

	if not is_on_floor():
		desired = CharacterVisualRig.RigAnimState.JUMP
		_action_anim_timer = 0.0
	elif _pose_timer > 0.0:
		desired = CharacterVisualRig.RigAnimState.POSE
	elif _action_anim_timer > 0.0:
		desired = CharacterVisualRig.RigAnimState.ACTION
	elif horiz_speed > 0.35:
		desired = CharacterVisualRig.RigAnimState.WALK
	else:
		desired = CharacterVisualRig.RigAnimState.IDLE

	current_state = desired
	if visual_rig != null:
		var sprinting: bool = Input.is_action_pressed("sprint") or _touch_sprint
		visual_rig.update_visual(
			delta,
			desired,
			horiz_speed,
			sprinting,
			camera.global_position,
			_last_move_dir
		)
