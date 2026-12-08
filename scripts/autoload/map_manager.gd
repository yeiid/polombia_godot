extends Node
## Autoload dedicado a la gestión completa de mapas/mundos de Polombia.
## Carga los recursos WorldData ordenados (1..N), controla transiciones con telón
## estilo diorama de cartón, navegación por portales y retorno al Menú Principal.

signal map_transition_started(target_title: String)
signal map_loaded(world: WorldData)

const MAIN_MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const WORLD_PATHS: Array[String] = [
	"res://data/worlds/world_01_selva.tres",
	"res://data/worlds/world_02_exito.tres",
	"res://data/worlds/world_03_noticiero.tres",
]

var _worlds: Array[WorldData] = []
var _by_id: Dictionary = {}
var _active_world_id: String = ""
var _transitioning: bool = false

var _transition_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _title_label: Label = null
var _subtitle_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_worlds()
	_build_transition_overlay()


func _load_worlds() -> void:
	_worlds.clear()
	_by_id.clear()

	for path: String in WORLD_PATHS:
		if not ResourceLoader.exists(path):
			push_warning("MapManager: No se encontró el mapa '%s'." % path)
			continue
		var res: Resource = load(path)
		if res is WorldData:
			var world: WorldData = res as WorldData
			if world.id == "":
				continue
			_worlds.append(world)
			_by_id[world.id] = world

	_worlds.sort_custom(func(a: WorldData, b: WorldData) -> bool: return a.order_index < b.order_index)


func _build_transition_overlay() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.name = "DioramaTransition"
	_transition_layer.layer = 100
	add_child(_transition_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.11, 0.08, 0.05, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	_transition_layer.add_child(_fade_rect)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.add_child(center)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	center.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 32)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.8, 0.08, 1.0))
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 18)
	_subtitle_label.add_theme_color_override("font_color", Color(0.94, 0.9, 0.82, 0.92))
	vbox.add_child(_subtitle_label)


func get_all_worlds() -> Array[WorldData]:
	return _worlds.duplicate()


func get_world(world_id: String) -> WorldData:
	if _by_id.has(world_id):
		return _by_id[world_id] as WorldData
	return null


func get_active_world() -> WorldData:
	return get_world(_active_world_id)


func get_next_world(world_id: String) -> WorldData:
	var current: WorldData = get_world(world_id)
	if current == null or current.next_world_id == "":
		return null
	return get_world(current.next_world_id)


func get_recommended_world() -> WorldData:
	for world: WorldData in _worlds:
		if not GameManager.is_world_completed(world.id):
			return world
	if not _worlds.is_empty():
		return _worlds[0]
	return null


func is_transitioning() -> bool:
	return _transitioning


func load_world(world_id: String) -> void:
	if _transitioning:
		return
	var world: WorldData = get_world(world_id)
	if world == null or world.scene_path == "":
		push_warning("MapManager: Mundo inválido '%s'." % world_id)
		return

	_active_world_id = world.id
	GameManager.last_world_id = world.id
	GameManager.is_reloading = false
	GameManager.reload_progress = 0.0
	GameManager.save_progress()

	_transition_to_scene(world.scene_path, world.display_name.to_upper(), world.subtitle, world)


func reload_current_world() -> void:
	if _active_world_id != "":
		load_world(_active_world_id)
	elif GameManager.current_world_id != "":
		load_world(GameManager.current_world_id)


func go_to_next_world() -> void:
	var source_id: String = _active_world_id if _active_world_id != "" else GameManager.current_world_id
	var next_world: WorldData = get_next_world(source_id)
	if next_world != null:
		load_world(next_world.id)
	else:
		GameManager.post_feedback("¡Campaña de Polombia completada! Volviendo al Menú Principal.", 3.5)
		go_to_main_menu()


func go_to_main_menu() -> void:
	if _transitioning:
		return
	_active_world_id = ""
	_transition_to_scene(MAIN_MENU_SCENE, "POLOMBIA", "Selección de Personaje y Mapas", null)


func _transition_to_scene(
	scene_path: String,
	banner_title: String,
	banner_subtitle: String,
	world_ref: WorldData
) -> void:
	_transitioning = true
	map_transition_started.emit(banner_title)
	get_tree().paused = false

	if _fade_rect != null:
		_title_label.text = banner_title
		_subtitle_label.text = banner_subtitle
		_fade_rect.visible = true
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		var fade_in: Tween = create_tween()
		fade_in.tween_property(_fade_rect, "color:a", 1.0, 0.22)
		await fade_in.finished

	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("MapManager: Error (%d) al cargar escena '%s'." % [err, scene_path])

	await get_tree().process_frame

	if world_ref != null:
		map_loaded.emit(world_ref)

	if _fade_rect != null:
		var fade_out: Tween = create_tween()
		fade_out.tween_property(_fade_rect, "color:a", 0.0, 0.28)
		await fade_out.finished
		_fade_rect.visible = false
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_transitioning = false
