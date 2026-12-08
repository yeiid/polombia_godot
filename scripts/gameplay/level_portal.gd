class_name LevelPortal
extends Area3D
## Portal físico estilo arco de cartón al final de cada mapa.
## Se desbloquea automáticamente al completar todas las misiones del mundo activo
## y permite viajar al siguiente mapa (o volver al Menú Principal tras el último mundo).

@export var destination_world_id: String = ""
@export var portal_title: String = "PORTAL DE SALIDA"
@export var require_all_missions: bool = true

@onready var portal_field: MeshInstance3D = $PortalField
@onready var portal_light: OmniLight3D = $PortalLight
@onready var status_label: Label3D = $StatusLabel

var is_unlocked: bool = false
var _elapsed: float = 0.0
var _field_mat: StandardMaterial3D = null


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("level_portals")
	collision_layer = 8 # Interactables
	collision_mask = 0

	_field_mat = StandardMaterial3D.new()
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_field_mat.emission_enabled = true
	_field_mat.roughness = 0.35
	if portal_field != null:
		portal_field.material_override = _field_mat

	GameManager.missions_updated.connect(_on_missions_updated)
	GameManager.world_completed.connect(_on_world_completed)
	_refresh_state()


func _process(delta: float) -> void:
	_elapsed += delta
	if portal_light != null:
		if is_unlocked:
			portal_light.light_energy = 3.6 + sin(_elapsed * 4.5) * 1.1
		else:
			portal_light.light_energy = 1.2 + sin(_elapsed * 2.0) * 0.3
	if portal_field != null and is_unlocked:
		portal_field.position.y = 1.85 + sin(_elapsed * 2.8) * 0.05


func _on_missions_updated(_world_id: String, _world_title: String, _missions: Array[Dictionary]) -> void:
	_refresh_state()


func _on_world_completed(_world_id: String, _world_title: String) -> void:
	_refresh_state()


func _get_destination_label() -> String:
	if destination_world_id == "":
		return "Menú Principal (Final)"
	var target_world: WorldData = MapManager.get_world(destination_world_id)
	if target_world != null:
		return target_world.display_name
	return destination_world_id


func _refresh_state() -> void:
	var ratio: Vector2i = GameManager.get_current_world_completion_ratio()
	var all_done: bool = GameManager.are_all_current_missions_completed()
	is_unlocked = (not require_all_missions) or all_done

	var dest_label: String = _get_destination_label()
	if is_unlocked:
		if _field_mat != null:
			_field_mat.albedo_color = Color(0.16, 0.88, 0.52, 0.56)
			_field_mat.emission = Color(0.24, 0.96, 0.58, 1.0)
			_field_mat.emission_energy_multiplier = 1.6
		if portal_light != null:
			portal_light.light_color = Color(0.32, 1.0, 0.62, 1.0)
		if status_label != null:
			status_label.text = "%s\nABIERTO -> %s\n[PULSA E]" % [portal_title, dest_label]
			status_label.modulate = Color(0.45, 1.0, 0.65, 1.0)
	else:
		if _field_mat != null:
			_field_mat.albedo_color = Color(0.75, 0.2, 0.16, 0.32)
			_field_mat.emission = Color(0.85, 0.25, 0.14, 1.0)
			_field_mat.emission_energy_multiplier = 0.6
		if portal_light != null:
			portal_light.light_color = Color(1.0, 0.42, 0.25, 1.0)
		if status_label != null:
			status_label.text = "%s\nCERRADO (%d/%d MISIONES)\nDestino: %s" % [
				portal_title,
				ratio.x,
				ratio.y,
				dest_label,
			]
			status_label.modulate = Color(1.0, 0.82, 0.35, 1.0)


func get_interact_prompt() -> String:
	var dest_label: String = _get_destination_label()
	if is_unlocked:
		return "[E] Cruzar portal -> %s" % dest_label
	var ratio: Vector2i = GameManager.get_current_world_completion_ratio()
	return "[E] Portal cerrado (%d/%d misiones) — o viaja libremente con [ESC]" % [ratio.x, ratio.y]


func interact(_player: Node3D) -> void:
	if not is_unlocked:
		var ratio: Vector2i = GameManager.get_current_world_completion_ratio()
		GameManager.post_feedback(
			"Completa las misiones (%d/%d) para abrir este portal, o cambia de mapa con [ESC]." % [ratio.x, ratio.y],
			3.0
		)
		return

	if destination_world_id == "":
		MapManager.go_to_main_menu()
	else:
		MapManager.load_world(destination_world_id)
