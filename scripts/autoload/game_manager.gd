extends Node
## Autoload global de estado del jugador, personaje seleccionado, arsenal contextual por mundo,
## sistema de poses del personaje, progreso de misiones y persistencia en user://.

signal health_changed(current: int, maximum: int)
signal credibility_changed(value: int)
signal character_changed(character: CharacterData)
signal loadout_changed(world_mode: String, available_weapons: Array[String], unlocked_weapons: Array[String])
signal active_ammo_changed(ammo_id: String, ammo_cfg: Dictionary)
signal ammo_counts_changed(magazine: Dictionary, reserve: Dictionary)
signal reload_state_changed(is_reloading: bool, progress: float)
signal camera_mode_changed(mode: String)
signal pose_performed(pose_id: String, pose_info: Dictionary, world_pos: Vector3)
signal missions_updated(world_id: String, world_title: String, missions: Array[Dictionary])
signal world_completed(world_id: String, world_title: String)
signal campaign_completed()
signal feedback_posted(message: String, duration: float)
signal interact_prompt_changed(prompt_text: String)
signal hazard_alert_changed(alert_text: String, active: bool)
signal touch_controls_mode_changed(active: bool)

const SAVE_PATH: String = "user://polombia_save_v2.json"
const LEGACY_SAVE_PATH: String = "user://polombia_save_v1.json"
const AMMO_DATA_PATH: String = "res://assets/data/municion.json"
const CAMERA_MODES: Array[String] = ["far", "shoulder"]

const POSE_CATALOG: Array[Dictionary] = [
	{
		"id": "firme_patria",
		"key": "F",
		"action": "pose_1",
		"name": "Firme por la Patria",
		"shout": "¡FIRME POR LA PATRIA!",
		"duration": 2.4,
		"color": "#facc15",
	},
	{
		"id": "discurso",
		"key": "G",
		"action": "pose_2",
		"name": "Discurso al Pueblo",
		"shout": "¡ME COMPROMETO A PROMETER!",
		"duration": 2.4,
		"color": "#38bdf8",
	},
	{
		"id": "victoria",
		"key": "Z",
		"action": "pose_3",
		"name": "Victoria Electoral",
		"shout": "¡GANAMOS EN LAS ENCUESTAS!",
		"duration": 2.2,
		"color": "#4ade80",
	},
	{
		"id": "inocente",
		"key": "X",
		"action": "pose_4",
		"name": "Yo No Fui",
		"shout": "¡ES UN MONTAJE DE CARTÓN!",
		"duration": 2.2,
		"color": "#f87171",
	},
]

var selected_character_id: String = "el_lloron"
var last_world_id: String = "selva"

var health: int = 100
var max_health: int = 100
var credibility: int = 50
var xp: int = 0
var worlds_completed: Array[String] = []

var ammo_catalog: Dictionary = {}
var ammo_reserve: Dictionary = {}
var magazine: Dictionary = {}
var current_world_mode: String = "exploration"
var world_available_weapons: Array[String] = ["flash"]
var unlocked_weapons: Array[String] = ["flash"]
var active_ammo: String = "flash"
var is_reloading: bool = false
var reload_progress: float = 0.0

var camera_mode: String = "far"
var touch_controls_mode: String = "auto"
var speed_multiplier: float = 1.0
var reload_multiplier: float = 1.0
var jump_multiplier: float = 1.0

var current_world_id: String = "selva"
var current_world_title: String = "Mundo 1: La Selva"
var current_missions: Array[Dictionary] = []
var _world_completion_notified: bool = false


func _ready() -> void:
	_ensure_input_actions()
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile"):
		get_tree().set_quit_on_go_back(false)
	_load_ammo_catalog()
	_load_save()
	_apply_character_stats(get_selected_character(), true)
	_reset_weapon_ammo_defaults()


func is_touch_controls_active() -> bool:
	if touch_controls_mode == "on":
		return true
	if touch_controls_mode == "off":
		return false
	return (
		OS.has_feature("android")
		or OS.has_feature("ios")
		or OS.has_feature("mobile")
		or DisplayServer.is_touchscreen_available()
	)


func cycle_touch_controls_mode() -> String:
	var order: Array[String] = ["auto", "on", "off"]
	var idx: int = order.find(touch_controls_mode)
	touch_controls_mode = order[(idx + 1) % order.size()]
	save_progress()
	touch_controls_mode_changed.emit(is_touch_controls_active())
	return touch_controls_mode


func get_selected_character() -> CharacterData:
	var data: CharacterData = CharacterRegistry.get_character(selected_character_id)
	if data != null and data.id != selected_character_id:
		selected_character_id = data.id
	return data


func select_character(character_id: String, notify: bool = true) -> CharacterData:
	var data: CharacterData = CharacterRegistry.get_character(character_id)
	if data == null:
		return null
	selected_character_id = data.id
	_apply_character_stats(data, true)
	save_progress()
	character_changed.emit(data)
	if notify:
		post_feedback("Personaje activo: %s (%s)" % [data.display_name, data.get_visual_mode_label()], 2.2)
	return data


func _apply_character_stats(data: CharacterData, refill_health: bool) -> void:
	if data == null:
		return
	speed_multiplier = data.speed_multiplier
	reload_multiplier = data.reload_multiplier
	jump_multiplier = data.jump_multiplier
	max_health = maxi(50, data.max_health)
	if refill_health:
		health = max_health
	else:
		health = mini(health, max_health)
	health_changed.emit(health, max_health)


func _load_ammo_catalog() -> void:
	ammo_catalog = {
		"flash": {
			"id": "flash",
			"name": "Cámara-Escáner",
			"shortName": "Escáner",
			"damage": 1,
			"cooldown": 0.28,
			"reloadTime": 0.85,
			"magazineSize": 10,
			"defaultReserve": 40,
			"infiniteReserve": true,
			"projectileSpeed": 0.0,
			"range": 24.0,
			"splashRadius": 0.0,
			"pellets": 1,
			"spread": 0.0,
			"autoFire": false,
			"effect": "reveal_stun",
			"color": "#facc15",
			"isRaycast": true,
		},
		"sello": {
			"id": "sello",
			"name": "Sello CENSURA",
			"shortName": "Sello",
			"damage": 3,
			"cooldown": 0.55,
			"reloadTime": 1.15,
			"magazineSize": 6,
			"defaultReserve": 30,
			"infiniteReserve": true,
			"projectileSpeed": 30.0,
			"range": 38.0,
			"splashRadius": 0.0,
			"pellets": 1,
			"spread": 0.0,
			"autoFire": false,
			"effect": "high_single",
			"color": "#c81e1e",
			"isRaycast": false,
		},
		"pistola": {
			"id": "pistola",
			"name": "Pistola Traumática 9mm",
			"shortName": "Pistola",
			"damage": 2,
			"cooldown": 0.22,
			"reloadTime": 0.95,
			"magazineSize": 12,
			"defaultReserve": 72,
			"infiniteReserve": true,
			"projectileSpeed": 42.0,
			"range": 46.0,
			"splashRadius": 0.0,
			"pellets": 1,
			"spread": 0.015,
			"autoFire": false,
			"effect": "bullet",
			"color": "#f59e0b",
			"isRaycast": false,
		},
		"escopeta": {
			"id": "escopeta",
			"name": "Escopeta de Goma",
			"shortName": "Escopeta",
			"damage": 2,
			"cooldown": 0.72,
			"reloadTime": 1.35,
			"magazineSize": 6,
			"defaultReserve": 24,
			"infiniteReserve": false,
			"projectileSpeed": 36.0,
			"range": 24.0,
			"splashRadius": 0.0,
			"pellets": 5,
			"spread": 0.095,
			"autoFire": false,
			"effect": "buckshot",
			"color": "#ef4444",
			"isRaycast": false,
		},
		"subfusil": {
			"id": "subfusil",
			"name": "Subfusil Hora 16",
			"shortName": "Subfusil",
			"damage": 2,
			"cooldown": 0.11,
			"reloadTime": 1.25,
			"magazineSize": 28,
			"defaultReserve": 112,
			"infiniteReserve": false,
			"projectileSpeed": 46.0,
			"range": 44.0,
			"splashRadius": 0.0,
			"pellets": 1,
			"spread": 0.038,
			"autoFire": true,
			"effect": "smg_auto",
			"color": "#38bdf8",
			"isRaycast": false,
		},
		"lanzagranadas": {
			"id": "lanzagranadas",
			"name": "Lanzagranadas de Cartón",
			"shortName": "Granadas",
			"damage": 6,
			"cooldown": 1.05,
			"reloadTime": 1.65,
			"magazineSize": 3,
			"defaultReserve": 9,
			"infiniteReserve": false,
			"projectileSpeed": 26.0,
			"range": 40.0,
			"splashRadius": 4.2,
			"pellets": 1,
			"spread": 0.01,
			"autoFire": false,
			"effect": "explosive_aoe",
			"color": "#ea580c",
			"isRaycast": false,
		},
	}

	if not FileAccess.file_exists(AMMO_DATA_PATH):
		return

	var raw_text: String = FileAccess.get_file_as_string(AMMO_DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Array:
		for entry_var: Variant in parsed:
			if entry_var is Dictionary:
				var entry: Dictionary = entry_var
				var ammo_id: String = str(entry.get("id", ""))
				if ammo_id != "":
					ammo_catalog[ammo_id] = entry


func _reset_weapon_ammo_defaults() -> void:
	for key: String in ammo_catalog.keys():
		var cfg: Dictionary = ammo_catalog[key] as Dictionary
		var mag_size: int = int(cfg.get("magazineSize", 6))
		var def_res: int = int(cfg.get("defaultReserve", mag_size * 4))
		magazine[key] = mag_size
		ammo_reserve[key] = def_res


func get_ammo_config(ammo_id: String = "") -> Dictionary:
	var key: String = active_ammo if ammo_id == "" else ammo_id
	if ammo_catalog.has(key):
		return ammo_catalog[key] as Dictionary
	return ammo_catalog["flash"] as Dictionary


func is_weapon_unlocked(weapon_id: String) -> bool:
	return unlocked_weapons.has(weapon_id)


func unlock_weapon(weapon_id: String, auto_equip: bool = true) -> bool:
	if not ammo_catalog.has(weapon_id):
		return false
	var newly_unlocked: bool = not unlocked_weapons.has(weapon_id)
	if not world_available_weapons.has(weapon_id):
		world_available_weapons.append(weapon_id)
	if newly_unlocked:
		unlocked_weapons.append(weapon_id)

	var cfg: Dictionary = get_ammo_config(weapon_id)
	var mag_size: int = int(cfg.get("magazineSize", 6))
	var def_res: int = int(cfg.get("defaultReserve", mag_size * 3))
	magazine[weapon_id] = mag_size
	ammo_reserve[weapon_id] = maxi(int(ammo_reserve.get(weapon_id, 0)), def_res)

	loadout_changed.emit(current_world_mode, world_available_weapons.duplicate(), unlocked_weapons.duplicate())
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())
	if auto_equip:
		set_active_ammo(weapon_id)
	return newly_unlocked


func add_ammo_reserve(weapon_id: String, amount: int) -> void:
	if not ammo_catalog.has(weapon_id):
		return
	ammo_reserve[weapon_id] = int(ammo_reserve.get(weapon_id, 0)) + maxi(0, amount)
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())


func refill_unlocked_ammo(multiplier: float = 1.0) -> void:
	for wid: String in unlocked_weapons:
		var cfg: Dictionary = get_ammo_config(wid)
		var mag_size: int = int(cfg.get("magazineSize", 6))
		var add_amt: int = maxi(1, roundi(float(mag_size * 2) * multiplier))
		ammo_reserve[wid] = int(ammo_reserve.get(wid, 0)) + add_amt
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())


func select_weapon_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= world_available_weapons.size():
		return
	var wid: String = world_available_weapons[slot_index]
	if not is_weapon_unlocked(wid):
		var cfg: Dictionary = get_ammo_config(wid)
		post_feedback("Arma bloqueada: recoge %s en las cajas del mapa." % str(cfg.get("name", wid)), 2.0)
		return
	set_active_ammo(wid)


func set_active_ammo(ammo_id: String) -> void:
	if not ammo_catalog.has(ammo_id) or not is_weapon_unlocked(ammo_id):
		return
	active_ammo = ammo_id
	is_reloading = false
	reload_progress = 0.0
	reload_state_changed.emit(false, 0.0)
	active_ammo_changed.emit(active_ammo, get_ammo_config(active_ammo))


func consume_shot(ammo_id: String = "") -> bool:
	var key: String = active_ammo if ammo_id == "" else ammo_id
	var current_mag: int = int(magazine.get(key, 0))
	if current_mag <= 0:
		return false
	magazine[key] = current_mag - 1
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())
	return true


func set_reload_state(reloading: bool, progress: float) -> void:
	is_reloading = reloading
	reload_progress = clampf(progress, 0.0, 1.0)
	reload_state_changed.emit(is_reloading, reload_progress)


func finish_reload(ammo_id: String = "") -> void:
	var key: String = active_ammo if ammo_id == "" else ammo_id
	var cfg: Dictionary = get_ammo_config(key)
	var max_mag: int = int(cfg.get("magazineSize", 6))
	var current_mag: int = int(magazine.get(key, 0))
	var needed: int = max_mag - current_mag
	if needed <= 0:
		set_reload_state(false, 0.0)
		return

	var infinite_res: bool = bool(cfg.get("infiniteReserve", false))
	var reserve_amt: int = int(ammo_reserve.get(key, 0))
	var to_load: int = mini(needed, reserve_amt)
	if infinite_res and to_load < needed:
		to_load = needed
	elif not infinite_res:
		ammo_reserve[key] = reserve_amt - to_load

	magazine[key] = current_mag + to_load
	set_reload_state(false, 0.0)
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())


func get_pose_info(pose_id: String) -> Dictionary:
	for entry: Dictionary in POSE_CATALOG:
		if str(entry.get("id", "")) == pose_id:
			return entry
	return {}


func notify_pose_performed(pose_id: String, world_pos: Vector3) -> void:
	var info: Dictionary = get_pose_info(pose_id)
	if info.is_empty():
		return
	pose_performed.emit(pose_id, info, world_pos)


func damage_player(amount: int, reason: String = "") -> void:
	health = clampi(health - amount, 0, max_health)
	health_changed.emit(health, max_health)
	if reason != "":
		post_feedback(reason, 2.2)
	if health <= 0:
		health = max_health
		add_credibility(-10)
		health_changed.emit(health, max_health)
		post_feedback("¡Atención médica de cartón! Reapareciendo con -10% credibilidad.", 3.0)


func heal_player(amount: int) -> void:
	health = clampi(health + amount, 0, max_health)
	health_changed.emit(health, max_health)


func add_credibility(delta: int) -> void:
	credibility = clampi(credibility + delta, 0, 100)
	credibility_changed.emit(credibility)
	save_progress()


func cycle_camera_mode() -> String:
	var idx: int = CAMERA_MODES.find(camera_mode)
	camera_mode = CAMERA_MODES[(idx + 1) % CAMERA_MODES.size()]
	camera_mode_changed.emit(camera_mode)
	return camera_mode


func post_feedback(message: String, duration: float = 2.6) -> void:
	feedback_posted.emit(message, duration)


func set_interact_prompt(prompt_text: String) -> void:
	interact_prompt_changed.emit(prompt_text)


func set_hazard_alert(alert_text: String, active: bool) -> void:
	hazard_alert_changed.emit(alert_text, active)


func register_world_from_data(world: WorldData) -> void:
	if world == null:
		return

	current_world_mode = world.world_mode
	world_available_weapons.clear()
	for w: String in world.available_weapons:
		if ammo_catalog.has(w):
			world_available_weapons.append(w)
	if world_available_weapons.is_empty():
		world_available_weapons.append("flash")

	unlocked_weapons.clear()
	for u: String in world.unlocked_weapons_start:
		if ammo_catalog.has(u):
			unlocked_weapons.append(u)
	if unlocked_weapons.is_empty():
		unlocked_weapons.append(world_available_weapons[0])

	_reset_weapon_ammo_defaults()
	active_ammo = unlocked_weapons[0]
	is_reloading = false
	reload_progress = 0.0

	# En mundo de tiroteos arrancamos con cámara al hombro para mejor puntería
	camera_mode = "shoulder" if world.is_shootout() else "far"
	camera_mode_changed.emit(camera_mode)

	register_world_missions(world.id, world.display_name, world.build_runtime_missions())
	loadout_changed.emit(current_world_mode, world_available_weapons.duplicate(), unlocked_weapons.duplicate())
	active_ammo_changed.emit(active_ammo, get_ammo_config(active_ammo))
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())


func register_world_missions(
	world_id: String,
	world_title: String,
	mission_defs: Array[Dictionary]
) -> void:
	current_world_id = world_id
	current_world_title = world_title
	last_world_id = world_id
	current_missions.clear()
	_world_completion_notified = false

	for def: Dictionary in mission_defs:
		current_missions.append({
			"id": str(def.get("id", "")),
			"title": str(def.get("title", "Misión")),
			"description": str(def.get("description", "")),
			"current": int(def.get("current", 0)),
			"target": maxi(1, int(def.get("target", 1))),
			"completed": false,
		})

	_apply_character_stats(get_selected_character(), true)
	set_interact_prompt("")
	set_hazard_alert("", false)
	missions_updated.emit(current_world_id, current_world_title, current_missions.duplicate(true))
	post_feedback(current_world_title, 2.5)


func advance_mission(
	mission_id: String,
	amount: int = 1,
	reward_credibility: int = 8,
	feedback_msg: String = ""
) -> bool:
	var updated: bool = false
	for m: Dictionary in current_missions:
		if str(m.get("id", "")) == mission_id:
			var cur: int = int(m.get("current", 0))
			var tgt: int = int(m.get("target", 1))
			if cur >= tgt:
				return false
			var next_val: int = mini(tgt, cur + amount)
			m["current"] = next_val
			m["completed"] = next_val >= tgt
			updated = true
			break

	if not updated:
		return false

	xp += 25
	if reward_credibility != 0:
		add_credibility(reward_credibility)

	if feedback_msg != "":
		post_feedback(feedback_msg, 2.6)

	missions_updated.emit(current_world_id, current_world_title, current_missions.duplicate(true))
	_check_world_completion()
	return true


func is_world_completed(world_id: String) -> bool:
	return worlds_completed.has(world_id)


func get_current_world_completion_ratio() -> Vector2i:
	var done: int = 0
	for m: Dictionary in current_missions:
		if bool(m.get("completed", false)):
			done += 1
	return Vector2i(done, current_missions.size())


func are_all_current_missions_completed() -> bool:
	if current_missions.is_empty():
		return false
	for m: Dictionary in current_missions:
		if not bool(m.get("completed", false)):
			return false
	return true


func _check_world_completion() -> void:
	if _world_completion_notified or not are_all_current_missions_completed():
		return

	_world_completion_notified = true
	if not worlds_completed.has(current_world_id):
		worlds_completed.append(current_world_id)
	save_progress()
	world_completed.emit(current_world_id, current_world_title)

	var next_world: WorldData = MapManager.get_next_world(current_world_id)
	if next_world != null:
		post_feedback(
			"¡%s completado! Portal abierto hacia %s." % [current_world_title, next_world.display_name],
			4.2
		)
	else:
		post_feedback("¡%s completado! Portal final abierto hacia el Menú." % current_world_title, 4.2)

	if worlds_completed.size() >= MapManager.get_all_worlds().size():
		campaign_completed.emit()


func load_world(world_id: String) -> void:
	MapManager.load_world(world_id)


func reset_progress() -> void:
	credibility = 50
	xp = 0
	worlds_completed.clear()
	last_world_id = "selva"
	_reset_weapon_ammo_defaults()
	_apply_character_stats(get_selected_character(), true)
	credibility_changed.emit(credibility)
	ammo_counts_changed.emit(magazine.duplicate(), ammo_reserve.duplicate())
	save_progress()


func save_progress() -> void:
	var payload: Dictionary = {
		"version": 2,
		"selected_character_id": selected_character_id,
		"last_world_id": last_world_id,
		"credibility": credibility,
		"xp": xp,
		"worlds_completed": worlds_completed,
		"touch_controls_mode": touch_controls_mode,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))
		file.close()


func _load_save() -> void:
	var path: String = SAVE_PATH if FileAccess.file_exists(SAVE_PATH) else LEGACY_SAVE_PATH
	if not FileAccess.file_exists(path):
		return
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	var saved_char: String = str(data.get("selected_character_id", selected_character_id))
	if CharacterRegistry.has_character(saved_char):
		selected_character_id = saved_char
	last_world_id = str(data.get("last_world_id", "selva"))
	credibility = clampi(int(data.get("credibility", 50)), 0, 100)
	xp = maxi(0, int(data.get("xp", 0)))
	var saved_touch: String = str(data.get("touch_controls_mode", "auto"))
	if saved_touch in ["auto", "on", "off"]:
		touch_controls_mode = saved_touch
	var saved_worlds: Variant = data.get("worlds_completed", [])
	if saved_worlds is Array:
		worlds_completed.clear()
		for item: Variant in saved_worlds:
			worlds_completed.append(str(item))


func _ensure_input_actions() -> void:
	var key_bindings: Dictionary = {
		"move_forward": [KEY_W, KEY_UP],
		"move_backward": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"reload": [KEY_R],
		"interact": [KEY_E],
		"camera_mode": [KEY_C],
		"ammo_1": [KEY_1],
		"ammo_2": [KEY_2],
		"ammo_3": [KEY_3],
		"ammo_4": [KEY_4],
		"pose_1": [KEY_F],
		"pose_2": [KEY_G],
		"pose_3": [KEY_Z],
		"pose_4": [KEY_X],
		"pause_menu": [KEY_ESCAPE],
	}
	for action_name: String in key_bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var codes: Array = key_bindings[action_name] as Array
			for code_var: Variant in codes:
				var ev: InputEventKey = InputEventKey.new()
				ev.physical_keycode = int(code_var) as Key
				InputMap.action_add_event(action_name, ev)
