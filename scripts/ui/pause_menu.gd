class_name PauseMenuController
extends CanvasLayer
## Overlay responsive de pausa y gestión en vivo [ESC].
## Permite cambiar de personaje al instante, viajar entre mapas, reiniciar el nivel
## actual o volver al Menú Principal adaptándose a cualquier resolución.

@onready var overlay: ColorRect = %Overlay
@onready var modal_panel: PanelContainer = %ModalPanel
@onready var character_grid: HBoxContainer = %CharacterGrid
@onready var world_list: VBoxContainer = %WorldList
@onready var active_info_label: Label = %ActiveInfoLabel
@onready var btn_resume: Button = %BtnResume
@onready var btn_restart: Button = %BtnRestart
@onready var btn_main_menu: Button = %BtnMainMenu
@onready var btn_touch_mode: Button = %BtnTouchMode

var _is_open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false

	btn_resume.pressed.connect(close_menu)
	btn_restart.pressed.connect(_on_restart_pressed)
	btn_main_menu.pressed.connect(_on_main_menu_pressed)
	if btn_touch_mode != null:
		btn_touch_mode.pressed.connect(_on_touch_mode_pressed)
		_refresh_touch_btn()
	overlay.resized.connect(_fit_modal_to_viewport)

	GameManager.character_changed.connect(func(_c: CharacterData) -> void:
		if _is_open:
			_rebuild_content()
	)


func _fit_modal_to_viewport() -> void:
	if modal_panel == null or overlay == null:
		return
	var vp: Vector2 = overlay.size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	var w: float = clampf(vp.x - 44.0, 320.0, 760.0)
	var h: float = clampf(vp.y - 40.0, 300.0, 560.0)
	modal_panel.custom_minimum_size = Vector2(w, h)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not MapManager.is_transitioning():
			toggle_menu()


func _unhandled_input(event: InputEvent) -> void:
	if MapManager.is_transitioning():
		return
	if event.is_action_pressed("pause_menu"):
		toggle_menu()
		get_viewport().set_input_as_handled()


func toggle_menu() -> void:
	if _is_open:
		close_menu()
	else:
		open_menu()


func open_menu() -> void:
	if _is_open or MapManager.is_transitioning():
		return
	_is_open = true
	overlay.visible = true
	get_tree().paused = true
	_fit_modal_to_viewport()
	_rebuild_content()


func close_menu() -> void:
	if not _is_open:
		return
	_is_open = false
	overlay.visible = false
	get_tree().paused = false


func _rebuild_content() -> void:
	var active_char: CharacterData = GameManager.get_selected_character()
	var char_name: String = active_char.display_name if active_char != null else "Sin personaje"
	var mode_str: String = active_char.get_visual_mode_label() if active_char != null else "PNG 2.5D"
	active_info_label.text = "Personaje: %s [%s]  |  Mapa: %s  |  Credibilidad: %d%%" % [
		char_name,
		mode_str,
		GameManager.current_world_title,
		GameManager.credibility,
	]

	for child: Node in character_grid.get_children():
		child.queue_free()

	for data: CharacterData in CharacterRegistry.get_all_characters():
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(54, 96)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_contents = true

		var margin: MarginContainer = MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 4)
		margin.add_theme_constant_override("margin_top", 4)
		margin.add_theme_constant_override("margin_right", 4)
		margin.add_theme_constant_override("margin_bottom", 4)
		btn.add_child(margin)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 2)
		margin.add_child(vbox)

		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture = data.load_sprite_texture()
		vbox.add_child(tex_rect)

		var name_lbl: Label = Label.new()
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.text = data.display_name
		vbox.add_child(name_lbl)

		if active_char != null and data.id == active_char.id:
			btn.modulate = Color(1.0, 0.92, 0.42, 1.0)
		var cid: String = data.id
		btn.pressed.connect(func() -> void:
			GameManager.select_character(cid)
			_rebuild_content()
		)
		character_grid.add_child(btn)

	for child: Node in world_list.get_children():
		child.queue_free()

	for world: WorldData in MapManager.get_all_worlds():
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 12)
		var tags: PackedStringArray = PackedStringArray()
		if world.id == GameManager.current_world_id:
			tags.append("ACTUAL")
		if GameManager.is_world_completed(world.id):
			tags.append("COMPLETADO")
		var suffix: String = "  [%s]" % " · ".join(tags) if not tags.is_empty() else ""
		btn.text = "%s — %s%s" % [world.display_name, world.subtitle, suffix]
		if world.id == GameManager.current_world_id:
			btn.modulate = Color(1.0, 0.92, 0.42, 1.0)
		elif GameManager.is_world_completed(world.id):
			btn.modulate = Color(0.6, 1.0, 0.72, 1.0)
		var wid: String = world.id
		btn.pressed.connect(func() -> void:
			close_menu()
			MapManager.load_world(wid)
		)
		world_list.add_child(btn)


func _on_restart_pressed() -> void:
	close_menu()
	MapManager.reload_current_world()


func _on_main_menu_pressed() -> void:
	close_menu()
	MapManager.go_to_main_menu()


func _on_touch_mode_pressed() -> void:
	GameManager.cycle_touch_controls_mode()
	_refresh_touch_btn()


func _refresh_touch_btn() -> void:
	if btn_touch_mode == null:
		return
	var labels: Dictionary = {"auto": "TÁCTIL: AUTO", "on": "TÁCTIL: SÍ", "off": "TÁCTIL: NO"}
	btn_touch_mode.text = str(labels.get(GameManager.touch_controls_mode, "TÁCTIL: AUTO"))
