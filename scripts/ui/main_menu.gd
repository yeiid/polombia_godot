class_name MainMenuController
extends Control
## Menú Principal responsive oficial de Polombia: Un Pueblo Viviente (Yeifran Hernandez Presenta).
## Se adapta dinámicamente a cualquier resolución y tamaño de ventana sin cortar encabezado,
## tarjetas de personaje ni botones de acción.

const POSTER_PATH: String = "res://assets/marketing/polombia_poster.jpg"

@onready var progress_summary_label: Label = %ProgressSummary
@onready var rig_status_label: Label = %RigStatusLabel
@onready var poster_column: Control = %PosterColumn
@onready var poster_rect: TextureRect = %PosterRect

@onready var preview_portrait: TextureRect = %PreviewPortrait
@onready var preview_name: Label = %PreviewName
@onready var preview_badge: Label = %PreviewBadge
@onready var preview_role: Label = %PreviewRole
@onready var preview_quote: Label = %PreviewQuote
@onready var preview_bio: Label = %PreviewBio
@onready var preview_glb_hint: Label = %PreviewGlbHint

@onready var stat_speed_bar: ProgressBar = %StatSpeedBar
@onready var stat_reload_bar: ProgressBar = %StatReloadBar
@onready var stat_jump_bar: ProgressBar = %StatJumpBar
@onready var stat_health_bar: ProgressBar = %StatHealthBar

@onready var roster_row: HBoxContainer = %RosterRow
@onready var map_list_vbox: VBoxContainer = %MapListVBox
@onready var selected_map_missions: Label = %SelectedMapMissions

@onready var btn_play: Button = %BtnPlay
@onready var btn_reset: Button = %BtnReset
@onready var btn_quit: Button = %BtnQuit

var _selected_world_id: String = "selva"
var _reset_armed: bool = false
var _char_buttons: Dictionary = {}
var _world_buttons: Dictionary = {}


func _ready() -> void:
	get_tree().paused = false
	var recommended: WorldData = MapManager.get_recommended_world()
	if recommended != null:
		_selected_world_id = recommended.id

	if ResourceLoader.exists(POSTER_PATH) and poster_rect != null:
		var poster_res: Resource = load(POSTER_PATH)
		if poster_res is Texture2D:
			poster_rect.texture = poster_res as Texture2D

	btn_play.pressed.connect(_on_play_pressed)
	btn_reset.pressed.connect(_on_reset_pressed)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())

	resized.connect(_apply_responsive_breakpoints)
	_build_character_roster()
	_build_world_cards()
	_refresh_all()
	_apply_responsive_breakpoints()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _apply_responsive_breakpoints() -> void:
	if poster_column != null:
		# Ocultar el póster lateral solo en ventanas muy estrechas (< 880px) para priorizar jugabilidad
		poster_column.visible = size.x >= 880.0


func _build_character_roster() -> void:
	for child: Node in roster_row.get_children():
		child.queue_free()
	_char_buttons.clear()

	for data: CharacterData in CharacterRegistry.get_all_characters():
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(56, 94)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
		vbox.add_theme_constant_override("separation", 3)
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

		var cid: String = data.id
		btn.pressed.connect(func() -> void:
			GameManager.select_character(cid, false)
			_refresh_all()
		)
		roster_row.add_child(btn)
		_char_buttons[cid] = btn


func _build_world_cards() -> void:
	for child: Node in map_list_vbox.get_children():
		child.queue_free()
	_world_buttons.clear()

	for world: WorldData in MapManager.get_all_worlds():
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 50)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", 12)
		var wid: String = world.id
		btn.pressed.connect(func() -> void:
			_selected_world_id = wid
			_refresh_worlds()
		)
		map_list_vbox.add_child(btn)
		_world_buttons[wid] = btn


func _refresh_all() -> void:
	_refresh_header()
	_refresh_character_preview()
	_refresh_worlds()


func _refresh_header() -> void:
	var all_worlds: Array[WorldData] = MapManager.get_all_worlds()
	var total_worlds: int = all_worlds.size()
	var done_worlds: int = GameManager.worlds_completed.size()
	progress_summary_label.text = "CAMPAÑA: %d/%d MUNDOS  |  CREDIBILIDAD: %d%%  |  XP: %d" % [
		done_worlds,
		total_worlds,
		GameManager.credibility,
		GameManager.xp,
	]

	var total_chars: int = CharacterRegistry.get_all_characters().size()
	var glb_ready: int = CharacterRegistry.get_glb_ready_count()
	var png_active: int = total_chars - glb_ready
	rig_status_label.text = "RIG: %d PNG 2.5D · %d GLB 3D | POSES [F][G][Z][X]" % [png_active, glb_ready]


func _refresh_character_preview() -> void:
	var data: CharacterData = GameManager.get_selected_character()
	if data == null:
		return

	preview_portrait.texture = data.load_sprite_texture()
	preview_name.text = data.display_name.to_upper()
	preview_role.text = data.role
	preview_quote.text = "\"%s\"" % data.quote
	preview_bio.text = data.bio

	var uses_glb: bool = data.uses_glb_now()
	preview_badge.text = "[%s]" % data.get_visual_mode_label()
	preview_badge.add_theme_color_override(
		"font_color",
		Color(0.35, 0.96, 0.62) if uses_glb else Color(0.98, 0.8, 0.08)
	)
	var pose_pngs: int = 0
	for p: Dictionary in GameManager.POSE_CATALOG:
		if data.has_pose_texture(str(p.get("id", ""))):
			pose_pngs += 1
	preview_glb_hint.text = "Poses PNG: %d/4  |  GLB: %s" % [pose_pngs, data.glb_path]

	stat_speed_bar.value = clampf((data.speed_multiplier - 0.75) / 0.5 * 100.0, 15.0, 100.0)
	stat_reload_bar.value = clampf((1.25 - data.reload_multiplier) / 0.6 * 100.0, 15.0, 100.0)
	stat_jump_bar.value = clampf((data.jump_multiplier - 0.8) / 0.4 * 100.0, 15.0, 100.0)
	stat_health_bar.value = clampf(float(data.max_health) / 140.0 * 100.0, 15.0, 100.0)
	_style_stat_bar(stat_speed_bar, Color(0.24, 0.76, 0.96, 1.0))
	_style_stat_bar(stat_reload_bar, Color(0.98, 0.76, 0.14, 1.0))
	_style_stat_bar(stat_jump_bar, data.accent_color)
	_style_stat_bar(stat_health_bar, Color(0.22, 0.82, 0.45, 1.0))

	for cid: String in _char_buttons.keys():
		var btn: Button = _char_buttons[cid] as Button
		if cid == data.id:
			btn.modulate = Color(1.0, 0.92, 0.42, 1.0)
		else:
			btn.modulate = Color(0.84, 0.8, 0.76, 0.9)


func _style_stat_bar(bar: ProgressBar, fill_color: Color) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.06, 0.04, 0.95)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)

	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)


func _refresh_worlds() -> void:
	var mode_tags: Dictionary = {
		"exploration": "EXPLORACIÓN",
		"shootout": "TIROTEO",
		"studio": "ESTUDIO TV",
	}

	for world: WorldData in MapManager.get_all_worlds():
		if not _world_buttons.has(world.id):
			continue
		var btn: Button = _world_buttons[world.id] as Button
		var done: bool = GameManager.is_world_completed(world.id)
		var status: String = "COMPLETADO" if done else str(mode_tags.get(world.world_mode, "MAPA"))
		btn.text = "%s  [%s]\n%s · %d misiones" % [
			world.short_name,
			status,
			world.subtitle,
			world.missions.size(),
		]
		if world.id == _selected_world_id:
			btn.modulate = Color(1.0, 0.92, 0.42, 1.0)
		elif done:
			btn.modulate = Color(0.62, 1.0, 0.72, 1.0)
		else:
			btn.modulate = Color.WHITE

	var selected: WorldData = MapManager.get_world(_selected_world_id)
	if selected != null:
		var lines: PackedStringArray = PackedStringArray()
		lines.append(selected.description)
		lines.append("")
		lines.append("MISIONES (%d):" % selected.missions.size())
		for m: MissionData in selected.missions:
			if m != null:
				lines.append("• %s (x%d)" % [m.title, m.target_count])
		selected_map_missions.text = "\n".join(lines)
		btn_play.text = "JUGAR %s" % selected.short_name.to_upper()


func _on_play_pressed() -> void:
	MapManager.load_world(_selected_world_id)


func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		btn_reset.text = "¿CONFIRMAR?"
		btn_reset.modulate = Color(1.0, 0.55, 0.48, 1.0)
		return
	_reset_armed = false
	btn_reset.text = "REINICIAR"
	btn_reset.modulate = Color.WHITE
	GameManager.reset_progress()
	_selected_world_id = "selva"
	_refresh_all()
