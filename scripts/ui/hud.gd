class_name HudController
extends CanvasLayer
## HUD limpio y contextual por mundo:
## - Izquierda: personaje activo, Salud, Credibilidad, Cámara [C] y Menú [ESC] (sin botones sobrantes)
## - Centro: checklist de misiones del mundo, avisos y alertas de peligro
## - Derecha: arsenal dinámico por mundo (Exploración / Tiroteo / Estudio) + barra de Poses [F][G][Z][X]

@onready var root_control: Control = %RootControl
@onready var char_portrait: TextureRect = %CharPortrait
@onready var char_name_label: Label = %CharNameLabel
@onready var char_mode_label: Label = %CharModeLabel

@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthValue
@onready var credibility_bar: ProgressBar = %CredibilityBar
@onready var credibility_label: Label = %CredibilityValue
@onready var camera_btn: Button = %CameraButton
@onready var menu_btn: Button = %MenuButton

@onready var world_title_label: Label = %WorldTitle
@onready var mission_list_label: Label = %MissionList
@onready var feedback_panel: PanelContainer = %FeedbackPanel
@onready var feedback_label: Label = %FeedbackLabel
@onready var hazard_panel: PanelContainer = %HazardPanel
@onready var hazard_label: Label = %HazardLabel
@onready var interact_panel: PanelContainer = %InteractPanel
@onready var interact_label: Label = %InteractLabel

@onready var weapon_mode_badge: Label = %WeaponModeBadge
@onready var weapon_name_label: Label = %WeaponName
@onready var weapon_ammo_label: Label = %WeaponAmmo
@onready var reload_bar: ProgressBar = %ReloadBar
@onready var ammo_grid: GridContainer = %AmmoGrid
@onready var pose_grid: GridContainer = %PoseGrid
@onready var controls_panel: PanelContainer = %ControlsPanel
@onready var controls_hint: Label = %ControlsHint

@onready var pause_menu: PauseMenuController = $PauseMenu

var _feedback_timer: float = 0.0
var _weapon_buttons: Dictionary = {}


func _ready() -> void:
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.credibility_changed.connect(_on_credibility_changed)
	GameManager.character_changed.connect(_on_character_changed)
	GameManager.loadout_changed.connect(_on_loadout_changed)
	GameManager.active_ammo_changed.connect(_on_active_ammo_changed)
	GameManager.ammo_counts_changed.connect(_on_ammo_counts_changed)
	GameManager.reload_state_changed.connect(_on_reload_state_changed)
	GameManager.camera_mode_changed.connect(_on_camera_mode_changed)
	GameManager.missions_updated.connect(_on_missions_updated)
	GameManager.feedback_posted.connect(_on_feedback_posted)
	GameManager.interact_prompt_changed.connect(_on_interact_prompt_changed)
	GameManager.hazard_alert_changed.connect(_on_hazard_alert_changed)
	GameManager.touch_controls_mode_changed.connect(_on_touch_controls_mode_changed)

	camera_btn.pressed.connect(func() -> void: GameManager.cycle_camera_mode())
	menu_btn.pressed.connect(func() -> void:
		if pause_menu != null:
			pause_menu.open_menu()
	)
	if root_control != null:
		root_control.resized.connect(_update_responsive_pills)

	feedback_panel.visible = false
	hazard_panel.visible = false
	interact_panel.visible = false
	reload_bar.visible = false

	_build_pose_buttons()
	_sync_initial_state()
	_on_touch_controls_mode_changed(GameManager.is_touch_controls_active())
	_update_responsive_pills()


func _on_touch_controls_mode_changed(active: bool) -> void:
	if controls_panel != null:
		controls_panel.visible = not active


func _update_responsive_pills() -> void:
	if root_control == null or interact_panel == null:
		return
	var max_pill_w: float = clampf(root_control.size.x - 64.0, 260.0, 520.0)
	interact_panel.custom_minimum_size = Vector2(max_pill_w, 0.0)


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(0.0, _feedback_timer - delta)
		if _feedback_timer == 0.0:
			feedback_panel.visible = false


func _sync_initial_state() -> void:
	_on_character_changed(GameManager.get_selected_character())
	_on_health_changed(GameManager.health, GameManager.max_health)
	_on_credibility_changed(GameManager.credibility)
	_on_camera_mode_changed(GameManager.camera_mode)
	_on_loadout_changed(
		GameManager.current_world_mode,
		GameManager.world_available_weapons,
		GameManager.unlocked_weapons
	)
	_on_active_ammo_changed(GameManager.active_ammo, GameManager.get_ammo_config())
	_on_ammo_counts_changed(GameManager.magazine, GameManager.ammo_reserve)
	_on_missions_updated(GameManager.current_world_id, GameManager.current_world_title, GameManager.current_missions)


func _build_pose_buttons() -> void:
	for child: Node in pose_grid.get_children():
		child.queue_free()

	for entry: Dictionary in GameManager.POSE_CATALOG:
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 11)
		var key_lbl: String = str(entry.get("key", "F"))
		var short_pose: String = str(entry.get("name", "Pose"))
		if short_pose == "Firme por la Patria":
			short_pose = "Patria"
		elif short_pose == "Discurso al Pueblo":
			short_pose = "Discurso"
		elif short_pose == "Victoria Electoral":
			short_pose = "Victoria"
		btn.text = "[%s] %s" % [key_lbl, short_pose]
		var pid: String = str(entry.get("id", ""))
		btn.pressed.connect(func() -> void:
			var players: Array[Node] = get_tree().get_nodes_in_group("player")
			if not players.is_empty() and players[0].has_method("trigger_pose"):
				players[0].call("trigger_pose", pid)
		)
		pose_grid.add_child(btn)


func _on_loadout_changed(
	world_mode: String,
	available_weapons: Array[String],
	_unlocked_weapons: Array[String]
) -> void:
	var mode_labels: Dictionary = {
		"exploration": "MODO EXPLORACIÓN",
		"shootout": "MODO TIROTEO · ARSENAL",
		"studio": "MODO ESTUDIO TV",
	}
	weapon_mode_badge.text = str(mode_labels.get(world_mode, "EQUIPO"))
	weapon_mode_badge.add_theme_color_override(
		"font_color",
		Color(1.0, 0.42, 0.32) if world_mode == "shootout" else Color(0.84, 0.72, 0.52)
	)

	if world_mode == "shootout":
		controls_hint.text = "WASD Mover | SHIFT Correr | ESPACIO Saltar | CLIC IZQ Disparar (mantener Subfusil) | R Recargar | 1-4 Armas | F/G/Z/X Poses | CLIC DER Cámara"
	else:
		controls_hint.text = "WASD Mover | SHIFT Correr | ESPACIO Saltar | E Interactuar | CLIC IZQ Escáner | F/G/Z/X Poses | CLIC DER Cámara | ESC Menú"

	for child: Node in ammo_grid.get_children():
		child.queue_free()
	_weapon_buttons.clear()

	ammo_grid.visible = available_weapons.size() > 1
	ammo_grid.columns = 2

	for i: int in range(available_weapons.size()):
		var wid: String = available_weapons[i]
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 11)
		var slot_idx: int = i
		btn.pressed.connect(func() -> void: GameManager.select_weapon_slot(slot_idx))
		ammo_grid.add_child(btn)
		_weapon_buttons[wid] = btn

	_refresh_ammo_display()
	_highlight_ammo_buttons(GameManager.active_ammo)


func _on_character_changed(data: CharacterData) -> void:
	if data == null:
		return
	char_name_label.text = data.display_name.to_upper()
	char_mode_label.text = "MODO: %s" % data.get_visual_mode_label()
	char_mode_label.add_theme_color_override(
		"font_color",
		Color(0.35, 0.96, 0.62) if data.uses_glb_now() else Color(0.98, 0.8, 0.08)
	)
	char_portrait.texture = data.load_sprite_texture()


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = float(maximum)
	health_bar.value = float(current)
	health_label.text = "%d / %d" % [current, maximum]


func _on_credibility_changed(value: int) -> void:
	credibility_bar.value = float(value)
	credibility_label.text = "%d%%" % value


func _on_camera_mode_changed(mode: String) -> void:
	var labels: Dictionary = {"far": "AMPLIA", "shoulder": "HOMBRO"}
	camera_btn.text = "CÁMARA: %s [C]" % str(labels.get(mode, mode.to_upper()))


func _on_active_ammo_changed(ammo_id: String, ammo_cfg: Dictionary) -> void:
	weapon_name_label.text = str(ammo_cfg.get("name", ammo_id)).to_upper()
	_refresh_ammo_display()
	_highlight_ammo_buttons(ammo_id)


func _on_ammo_counts_changed(_magazine: Dictionary, _reserve: Dictionary) -> void:
	_refresh_ammo_display()


func _refresh_ammo_display() -> void:
	var active_id: String = GameManager.active_ammo
	var cfg: Dictionary = GameManager.get_ammo_config(active_id)
	var mag_val: int = int(GameManager.magazine.get(active_id, 0))
	var inf_res: bool = bool(cfg.get("infiniteReserve", false))
	var res_txt: String = "∞" if inf_res else str(int(GameManager.ammo_reserve.get(active_id, 0)))
	weapon_ammo_label.text = "%d / %s" % [mag_val, res_txt]

	for i: int in range(GameManager.world_available_weapons.size()):
		var wid: String = GameManager.world_available_weapons[i]
		if not _weapon_buttons.has(wid):
			continue
		var btn: Button = _weapon_buttons[wid] as Button
		var wcfg: Dictionary = GameManager.get_ammo_config(wid)
		var short_name: String = str(wcfg.get("shortName", wid))
		if GameManager.is_weapon_unlocked(wid):
			btn.text = "[%d] %s (%d)" % [i + 1, short_name, int(GameManager.magazine.get(wid, 0))]
			btn.disabled = false
		else:
			btn.text = "[%d] %s [CAJA]" % [i + 1, short_name]
			btn.disabled = false


func _highlight_ammo_buttons(active_id: String) -> void:
	for wid: String in _weapon_buttons.keys():
		var btn: Button = _weapon_buttons[wid] as Button
		if not GameManager.is_weapon_unlocked(wid):
			btn.modulate = Color(0.58, 0.54, 0.5, 0.85)
		elif wid == active_id:
			var cfg: Dictionary = GameManager.get_ammo_config(wid)
			btn.modulate = Color.html(str(cfg.get("color", "#facc15"))).lightened(0.2)
		else:
			btn.modulate = Color.WHITE


func _on_reload_state_changed(is_reloading: bool, progress: float) -> void:
	reload_bar.visible = is_reloading
	reload_bar.value = progress * 100.0


func _on_missions_updated(_world_id: String, world_title: String, missions: Array[Dictionary]) -> void:
	world_title_label.text = world_title.to_upper()
	var lines: PackedStringArray = PackedStringArray()
	for m: Dictionary in missions:
		var done: bool = bool(m.get("completed", false))
		var mark: String = "[OK]" if done else "[ ]"
		var cur: int = int(m.get("current", 0))
		var tgt: int = int(m.get("target", 1))
		lines.append("%s %s (%d/%d)" % [mark, str(m.get("title", "")), cur, tgt])
	mission_list_label.text = "\n".join(lines)


func _on_feedback_posted(message: String, duration: float) -> void:
	feedback_label.text = message
	feedback_panel.visible = true
	_feedback_timer = maxf(0.5, duration)


func _on_interact_prompt_changed(prompt_text: String) -> void:
	interact_label.text = prompt_text
	interact_panel.visible = prompt_text != ""


func _on_hazard_alert_changed(alert_text: String, active: bool) -> void:
	hazard_label.text = alert_text
	hazard_panel.visible = active and alert_text != ""
