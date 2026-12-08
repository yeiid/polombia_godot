class_name LandmineHazard
extends Node3D
## Mina quiebra-patas satírica exclusiva de Mundo 1 (La Selva).
## Detecta proximidad del jugador, permite marcarla con [1] Flash/Escáner
## y desactivarla de forma segura con [E]. Si se pisa armada, daña y empuja.

@export var mine_label: String = "Mina Quiebra-Patas"
@export var mission_id: String = "selva_minas"
@export var damage_amount: int = 25
@export var credibility_reward: int = 10

var is_detected: bool = false
var is_defused: bool = false

var _player_in_detect_zone: bool = false
var _beacon_mesh: MeshInstance3D = null
var _flag_mesh: Node3D = null
var _status_label: Label3D = null
var _blink_time: float = 0.0


func _ready() -> void:
	add_to_group("landmines")
	add_to_group("interactables")

	_beacon_mesh = get_node_or_null("Beacon") as MeshInstance3D
	_flag_mesh = get_node_or_null("SafeFlag") as Node3D
	_status_label = get_node_or_null("StatusLabel") as Label3D
	if _status_label != null:
		_status_label.outline_size = 14
		_status_label.outline_modulate = Color(0.08, 0.06, 0.04, 1.0)
		_status_label.visibility_range_end = 16.0
		_status_label.visibility_range_end_margin = 3.0
		_status_label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	if _flag_mesh != null:
		_flag_mesh.visible = false

	var detect_area: Area3D = get_node_or_null("DetectZone") as Area3D
	if detect_area != null:
		detect_area.body_entered.connect(_on_detect_body_entered)
		detect_area.body_exited.connect(_on_detect_body_exited)

	var trigger_area: Area3D = get_node_or_null("TriggerZone") as Area3D
	if trigger_area != null:
		trigger_area.body_entered.connect(_on_trigger_body_entered)

	_refresh_visuals()


func _process(delta: float) -> void:
	if is_defused:
		return
	_blink_time += delta
	if _beacon_mesh != null:
		var pulse_speed: float = 10.0 if _player_in_detect_zone else 3.0
		_beacon_mesh.visible = is_detected or _player_in_detect_zone
		var scale_factor: float = 1.0 + sin(_blink_time * pulse_speed) * 0.2
		_beacon_mesh.scale = Vector3.ONE * scale_factor


func get_interact_prompt() -> String:
	if is_defused:
		return ""
	return "[E] Desactivar %s" % mine_label


func scan_with_flash() -> void:
	if is_defused:
		return
	if not is_detected:
		is_detected = true
		_refresh_visuals()
		GameManager.post_feedback("¡%s detectada y señalizada! Acércate y pulsa [E] para desactivarla." % mine_label, 2.6)


func interact(_player: Node3D) -> void:
	if is_defused:
		return
	is_defused = true
	is_detected = true
	_player_in_detect_zone = false
	GameManager.set_hazard_alert("", false)
	_refresh_visuals()
	GameManager.advance_mission(
		mission_id,
		1,
		credibility_reward,
		"¡%s desactivada! Zona asegurada (+%d%% credibilidad)." % [mine_label, credibility_reward]
	)


func _on_detect_body_entered(body: Node3D) -> void:
	if is_defused or not body.is_in_group("player"):
		return
	_player_in_detect_zone = true
	is_detected = true
	_refresh_visuals()
	GameManager.set_hazard_alert(
		"¡ALERTA! %s muy cerca — detente y pulsa [E] para desactivarla" % mine_label,
		true
	)


func _on_detect_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_player_in_detect_zone = false
	GameManager.set_hazard_alert("", false)


func _on_trigger_body_entered(body: Node3D) -> void:
	if is_defused or not body.is_in_group("player"):
		return
	# Detonación satírica no letal: empuje + daño + reubicación segura
	if body is CharacterBody3D:
		var cb: CharacterBody3D = body as CharacterBody3D
		var push_dir: Vector3 = (cb.global_position - global_position)
		push_dir.y = 0.0
		if push_dir.length() < 0.05:
			push_dir = Vector3.BACK
		push_dir = push_dir.normalized()
		cb.velocity = push_dir * 8.5 + Vector3(0.0, 7.5, 0.0)
	is_detected = true
	_refresh_visuals()
	GameManager.damage_player(damage_amount, "¡BOOM! Pisaste una %s (-%d salud). Desactívala con [E]." % [mine_label, damage_amount])


func _refresh_visuals() -> void:
	if _flag_mesh != null:
		_flag_mesh.visible = is_defused
	if _beacon_mesh != null:
		_beacon_mesh.visible = (not is_defused) and (is_detected or _player_in_detect_zone)
	if _status_label != null:
		if is_defused:
			_status_label.text = "DESACTIVADA"
			_status_label.modulate = Color(0.35, 0.95, 0.55)
		elif is_detected:
			_status_label.text = "PELIGRO: MINA [E]"
			_status_label.modulate = Color(1.0, 0.3, 0.25)
		else:
			_status_label.text = ""
