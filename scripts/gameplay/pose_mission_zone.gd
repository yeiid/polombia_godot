class_name PoseMissionZone
extends Area3D
## Punto de foto / pose patriótica dentro de un mapa.
## Cuando el jugador entra en el radio y ejecuta la pose requerida (ej. [F] Firme por la Patria),
## dispara un destello de flash fotográfico y completa la misión de pose del mundo.

@export var zone_title: String = "Punto de Foto Oficial"
@export var prompt_hint: String = "Pulsa [F]: ¡Firme por la Patria!"
@export var required_poses: Array[String] = ["firme_patria"]
@export var mission_id: String = ""
@export var completion_message: String = "¡Foto oficial publicada en primera plana!"
@export var credibility_reward: int = 12
@export var trigger_radius: float = 4.2

@onready var ring_mesh: MeshInstance3D = $RingMesh
@onready var spot_light: OmniLight3D = $SpotLight
@onready var label_node: Label3D = $Label

var completed: bool = false
var _ring_mat: StandardMaterial3D = null
var _elapsed: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	add_to_group("pose_zones")
	add_to_group("interactables")
	collision_layer = 8
	collision_mask = 0

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.98, 0.8, 0.08, 1.0)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.98, 0.78, 0.1, 1.0)
	_ring_mat.emission_energy_multiplier = 0.75
	_ring_mat.roughness = 0.45
	if ring_mesh != null:
		ring_mesh.material_override = _ring_mat
	if label_node != null:
		label_node.outline_size = 14
		label_node.outline_modulate = Color(0.08, 0.06, 0.04, 1.0)
		label_node.visibility_range_end = 22.0
		label_node.visibility_range_end_margin = 4.0
		label_node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	GameManager.pose_performed.connect(_on_pose_performed)
	_refresh_visuals()


func _process(delta: float) -> void:
	_elapsed += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if spot_light != null:
			spot_light.light_energy = 16.0 * (_flash_timer / 0.35)
	elif spot_light != null:
		spot_light.light_energy = 1.6 if completed else (2.4 + sin(_elapsed * 3.5) * 0.6)


func get_interact_prompt() -> String:
	if completed:
		return ""
	return "%s — %s" % [zone_title, prompt_hint]


func interact(_player: Node3D) -> void:
	if completed:
		return
	GameManager.post_feedback("%s (%s)" % [zone_title, prompt_hint], 2.2)


func _on_pose_performed(pose_id: String, _pose_info: Dictionary, world_pos: Vector3) -> void:
	if completed:
		return
	var dist: float = Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length()
	if dist > trigger_radius:
		return

	if not required_poses.is_empty() and not required_poses.has(pose_id):
		GameManager.post_feedback("En '%s' necesitas: %s" % [zone_title, prompt_hint], 2.2)
		return

	completed = true
	_flash_timer = 0.35
	_refresh_visuals()

	if mission_id != "":
		GameManager.advance_mission(
			mission_id,
			1,
			credibility_reward,
			"%s (+%d%% credibilidad)" % [completion_message, credibility_reward]
		)
	else:
		GameManager.post_feedback(completion_message, 2.8)


func _refresh_visuals() -> void:
	if _ring_mat != null:
		if completed:
			_ring_mat.albedo_color = Color(0.24, 0.92, 0.52, 1.0)
			_ring_mat.emission = Color(0.24, 0.92, 0.52, 1.0)
			_ring_mat.emission_energy_multiplier = 0.55
		else:
			_ring_mat.albedo_color = Color(0.98, 0.8, 0.08, 1.0)
			_ring_mat.emission = Color(0.98, 0.8, 0.08, 1.0)
			_ring_mat.emission_energy_multiplier = 0.85

	if spot_light != null:
		spot_light.light_color = Color(0.35, 1.0, 0.62, 1.0) if completed else Color(1.0, 0.9, 0.45, 1.0)

	if label_node != null:
		if completed:
			label_node.text = "%s\n[¡POSE CAPTURADA!]" % zone_title
			label_node.modulate = Color(0.42, 0.98, 0.6, 1.0)
		else:
			label_node.text = "%s\n%s" % [zone_title, prompt_hint]
			label_node.modulate = Color(1.0, 0.9, 0.32, 1.0)
