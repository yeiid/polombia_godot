class_name MobileControls
extends Control
## Controles táctiles multitáctil para móviles/tablets (Android, iOS y pantallas táctiles).
## - Mitad izquierda: joystick virtual adaptativo (con sprint automático al borde exterior).
## - Mitad derecha vacía: arrastre para rotar cámara suavemente.
## - Arco inferior derecho: botones de Disparar/Escáner (con apuntado al arrastrar),
##   Saltar, Recargar e Interactuar [E].

var _move_idx: int = -1
var _look_idx: int = -1
var _fire_idx: int = -1
var _jump_idx: int = -1
var _reload_idx: int = -1
var _interact_idx: int = -1

var _joy_origin: Vector2 = Vector2.ZERO
var _joy_offset: Vector2 = Vector2.ZERO
var _joy_radius: float = 68.0
var _joy_sprinting: bool = false

var _fire_label: String = "DISPARAR"
var _fire_color: Color = Color(0.98, 0.72, 0.14, 1.0)
var _has_interact_prompt: bool = false
var _pulse_time: float = 0.0
var _hud_blocking_panels: Array[Control] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_reset_joy_rest_origin)
	visibility_changed.connect(_on_visibility_changed)

	GameManager.touch_controls_mode_changed.connect(_on_touch_mode_changed)
	GameManager.active_ammo_changed.connect(_on_active_ammo_changed)
	GameManager.interact_prompt_changed.connect(_on_interact_prompt_changed)

	_collect_hud_panels()
	_refresh_active_weapon_visual(GameManager.active_ammo, GameManager.get_ammo_config())
	_reset_joy_rest_origin()
	_on_touch_mode_changed(GameManager.is_touch_controls_active())


func _collect_hud_panels() -> void:
	_hud_blocking_panels.clear()
	var parent_ctrl: Node = get_parent()
	if parent_ctrl == null:
		return
	for node_name: String in ["LeftPanel", "RightPanel"]:
		var found: Node = parent_ctrl.find_child(node_name, true, false)
		if found is Control:
			_hud_blocking_panels.append(found as Control)


func _on_touch_mode_changed(active: bool) -> void:
	visible = active
	if not active:
		_release_all()
	else:
		_reset_joy_rest_origin()
		queue_redraw()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_release_all()


func _on_active_ammo_changed(ammo_id: String, ammo_cfg: Dictionary) -> void:
	_refresh_active_weapon_visual(ammo_id, ammo_cfg)


func _refresh_active_weapon_visual(ammo_id: String, ammo_cfg: Dictionary) -> void:
	if ammo_id == "flash":
		_fire_label = "ESCÁNER"
	elif ammo_id == "sello":
		_fire_label = "SELLO"
	else:
		_fire_label = "DISPARAR"
	_fire_color = Color.html(str(ammo_cfg.get("color", "#facc15")))
	queue_redraw()


func _on_interact_prompt_changed(prompt_text: String) -> void:
	_has_interact_prompt = prompt_text != ""
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if get_tree().paused or MapManager.is_transitioning():
		if _move_idx != -1 or _fire_idx != -1 or _look_idx != -1:
			_release_all()
		return
	if _has_interact_prompt:
		_pulse_time += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused or MapManager.is_transitioning():
		return

	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var idx: int = ev.index
	var pos: Vector2 = ev.position

	if ev.pressed:
		if _is_inside_hud_panel(pos):
			return

		var layout: Dictionary = _get_button_layout()
		var hit_btn: String = _hit_test_button(pos, layout)
		if hit_btn == "fire" and _fire_idx == -1:
			_fire_idx = idx
			var p: Node = _get_player()
			if p != null and p.has_method("set_touch_fire"):
				p.call("set_touch_fire", true)
			queue_redraw()
			return
		if hit_btn == "jump" and _jump_idx == -1:
			_jump_idx = idx
			var p: Node = _get_player()
			if p != null and p.has_method("trigger_touch_jump"):
				p.call("trigger_touch_jump")
			queue_redraw()
			return
		if hit_btn == "reload" and _reload_idx == -1:
			_reload_idx = idx
			var p: Node = _get_player()
			if p != null and p.has_method("trigger_touch_reload"):
				p.call("trigger_touch_reload")
			queue_redraw()
			return
		if hit_btn == "interact" and _interact_idx == -1:
			_interact_idx = idx
			var p: Node = _get_player()
			if p != null and p.has_method("trigger_touch_interact"):
				p.call("trigger_touch_interact")
			queue_redraw()
			return

		if pos.x < size.x * 0.45 and _move_idx == -1:
			_move_idx = idx
			var s: float = _ui_scale()
			_joy_radius = 66.0 * s
			var pad: float = _joy_radius + 26.0 * s
			_joy_origin = Vector2(
				clampf(pos.x, pad, maxf(pad, size.x * 0.42)),
				clampf(pos.y, maxf(pad, size.y * 0.48), size.y - pad)
			)
			_update_joystick(pos)
			return

		if pos.x >= size.x * 0.45 and _look_idx == -1:
			_look_idx = idx
			return
	else:
		if idx == _move_idx:
			_move_idx = -1
			_joy_offset = Vector2.ZERO
			_joy_sprinting = false
			_reset_joy_rest_origin()
			var p: Node = _get_player()
			if p != null and p.has_method("set_touch_move"):
				p.call("set_touch_move", Vector2.ZERO, false)
			queue_redraw()
		elif idx == _fire_idx:
			_fire_idx = -1
			var p: Node = _get_player()
			if p != null and p.has_method("set_touch_fire"):
				p.call("set_touch_fire", false)
			queue_redraw()
		elif idx == _jump_idx:
			_jump_idx = -1
			queue_redraw()
		elif idx == _reload_idx:
			_reload_idx = -1
			queue_redraw()
		elif idx == _interact_idx:
			_interact_idx = -1
			queue_redraw()
		elif idx == _look_idx:
			_look_idx = -1


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	var idx: int = ev.index
	if idx == _move_idx:
		_update_joystick(ev.position)
	elif idx == _look_idx:
		var p: Node = _get_player()
		if p != null and p.has_method("add_camera_look_delta"):
			p.call("add_camera_look_delta", ev.relative)
	elif idx == _fire_idx:
		# Permitir apuntar con el mismo pulgar mientras se mantiene el disparo (ej. Subfusil)
		var p: Node = _get_player()
		if p != null and p.has_method("add_camera_look_delta"):
			p.call("add_camera_look_delta", ev.relative * 0.85)


func _update_joystick(touch_pos: Vector2) -> void:
	var delta: Vector2 = touch_pos - _joy_origin
	if delta.length() > _joy_radius:
		delta = delta.normalized() * _joy_radius
	_joy_offset = delta
	var norm_vec: Vector2 = delta / maxf(1.0, _joy_radius)
	_joy_sprinting = norm_vec.length() >= 0.85
	var p: Node = _get_player()
	if p != null and p.has_method("set_touch_move"):
		p.call("set_touch_move", norm_vec, _joy_sprinting)
	queue_redraw()


func _release_all() -> void:
	_move_idx = -1
	_look_idx = -1
	_fire_idx = -1
	_jump_idx = -1
	_reload_idx = -1
	_interact_idx = -1
	_joy_offset = Vector2.ZERO
	_joy_sprinting = false
	_reset_joy_rest_origin()
	var p: Node = _get_player()
	if p != null:
		if p.has_method("set_touch_move"):
			p.call("set_touch_move", Vector2.ZERO, false)
		if p.has_method("set_touch_fire"):
			p.call("set_touch_fire", false)
	queue_redraw()


func _get_player() -> Node:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	return players[0] if not players.is_empty() else null


func _is_inside_hud_panel(pos: Vector2) -> bool:
	for panel: Control in _hud_blocking_panels:
		if is_instance_valid(panel) and panel.visible and panel.get_global_rect().has_point(pos):
			return true
	return false


func _ui_scale() -> float:
	if size.x <= 1.0 or size.y <= 1.0:
		return 1.0
	return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.72, 1.35)


func _reset_joy_rest_origin() -> void:
	var s: float = _ui_scale()
	_joy_radius = 66.0 * s
	_joy_origin = Vector2(124.0 * s, maxf(140.0 * s, size.y - 122.0 * s))
	queue_redraw()


func _get_button_layout() -> Dictionary:
	var s: float = _ui_scale()
	var w: float = maxf(320.0, size.x)
	var h: float = maxf(240.0, size.y)
	return {
		"fire": {
			"pos": Vector2(w - 104.0 * s, h - 118.0 * s),
			"radius": 48.0 * s,
			"label": _fire_label,
			"color": _fire_color,
			"active": _fire_idx != -1,
		},
		"jump": {
			"pos": Vector2(w - 216.0 * s, h - 92.0 * s),
			"radius": 35.0 * s,
			"label": "SALTAR",
			"color": Color(0.35, 0.85, 0.55, 1.0),
			"active": _jump_idx != -1,
		},
		"reload": {
			"pos": Vector2(w - 202.0 * s, h - 180.0 * s),
			"radius": 29.0 * s,
			"label": "REC [R]",
			"color": Color(0.38, 0.78, 0.98, 1.0),
			"active": _reload_idx != -1,
		},
		"interact": {
			"pos": Vector2(w - 102.0 * s, h - 222.0 * s),
			"radius": 34.0 * s,
			"label": "USAR [E]",
			"color": Color(0.98, 0.84, 0.16, 1.0) if _has_interact_prompt else Color(0.75, 0.65, 0.48, 0.8),
			"active": _interact_idx != -1,
			"highlight": _has_interact_prompt,
		},
	}


func _hit_test_button(pos: Vector2, layout: Dictionary) -> String:
	for key: String in ["fire", "jump", "reload", "interact"]:
		var btn: Dictionary = layout[key] as Dictionary
		var center: Vector2 = btn["pos"] as Vector2
		var rad: float = float(btn["radius"]) * 1.15
		if pos.distance_to(center) <= rad:
			return key
	return ""


func _draw() -> void:
	if not visible or size.x < 100.0 or size.y < 100.0:
		return

	var s: float = _ui_scale()
	var font: Font = ThemeDB.fallback_font
	var active_joy: bool = _move_idx != -1

	# Joystick virtual (base + aro de sprint + perilla)
	var base_fill: Color = Color(0.11, 0.08, 0.05, 0.52 if active_joy else 0.36)
	var base_border: Color = Color(0.98, 0.8, 0.08, 0.88 if _joy_sprinting else 0.68)
	draw_circle(_joy_origin, _joy_radius, base_fill)
	draw_arc(_joy_origin, _joy_radius, 0.0, TAU, 40, base_border, 2.5 * s, true)
	draw_arc(_joy_origin, _joy_radius * 0.85, 0.0, TAU, 32, Color(0.98, 0.8, 0.08, 0.25), 1.2 * s, true)

	var knob_pos: Vector2 = _joy_origin + _joy_offset
	var knob_r: float = 27.0 * s
	var knob_col: Color = Color(0.98, 0.82, 0.16, 0.9) if _joy_sprinting else Color(0.88, 0.72, 0.48, 0.82)
	draw_circle(knob_pos, knob_r, knob_col)
	draw_arc(knob_pos, knob_r, 0.0, TAU, 28, Color(0.18, 0.12, 0.07, 0.9), 2.0 * s, true)

	if font != null:
		var joy_txt: String = "CORRER" if _joy_sprinting else "MOVER"
		var jsize: int = maxi(10, int(11.0 * s))
		var tw: float = font.get_string_size(joy_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, jsize).x
		draw_string(
			font,
			_joy_origin + Vector2(-tw * 0.5, _joy_radius + 16.0 * s),
			joy_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			jsize,
			Color(0.98, 0.88, 0.55, 0.72)
		)

	# Botones táctiles derechos
	var layout: Dictionary = _get_button_layout()
	for key: String in ["fire", "jump", "reload", "interact"]:
		var btn: Dictionary = layout[key] as Dictionary
		var center: Vector2 = btn["pos"] as Vector2
		var rad: float = float(btn["radius"])
		var col: Color = btn["color"] as Color
		var is_active: bool = bool(btn.get("active", false))
		var is_hl: bool = bool(btn.get("highlight", false))

		var fill_alpha: float = 0.76 if is_active else (0.58 if is_hl else 0.44)
		var bg: Color = col.darkened(0.62)
		bg.a = fill_alpha
		draw_circle(center, rad, bg)

		var pulse: float = 1.0 + sin(_pulse_time * 7.0) * 0.07 if is_hl else 1.0
		draw_arc(center, rad * pulse, 0.0, TAU, 36, col, (3.2 if is_hl or is_active else 2.2) * s, true)

		if font != null:
			var lbl: String = str(btn["label"])
			var fsize: int = maxi(10, int((13.0 if key == "fire" else 11.0) * s))
			var sz: Vector2 = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			draw_string(
				font,
				center + Vector2(-sz.x * 0.5, sz.y * 0.3),
				lbl,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				fsize,
				Color(1.0, 0.98, 0.92, 0.96)
			)
