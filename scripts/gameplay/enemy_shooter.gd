class_name EnemyShooter
extends CharacterBody3D
## Enemigo armado de cartón para el mundo de tiroteos (Mundo 2: El Éxito de Cartagena).
## Patrulla entre coberturas, detecta línea de visión hacia el jugador, telegrafía su disparo
## con destello de advertencia y dispara proyectiles esquivables. Soporta variante Jefe.

@export var enemy_name: String = "Atracador de Pasillo"
@export var max_hp: int = 8
@export var is_boss: bool = false
@export var mission_id: String = "exito_tiroteo"
@export var credibility_reward: int = 10
@export var detection_range: float = 24.0
@export var fire_interval: float = 1.65
@export var burst_count: int = 1
@export var shot_damage: int = 10
@export var shot_speed: float = 17.5
@export var patrol_offset: Vector3 = Vector3(2.8, 0.0, 0.0)
@export var move_speed: float = 2.3
@export var body_color: Color = Color(0.78, 0.24, 0.18, 1.0)

@onready var visual_root: Node3D = $VisualRoot
@onready var body_mesh: MeshInstance3D = $VisualRoot/Body
@onready var muzzle: Marker3D = $VisualRoot/Muzzle
@onready var telegraph_light: OmniLight3D = $VisualRoot/TelegraphLight
@onready var title_label: Label3D = $TitleLabel
@onready var col_shape: CollisionShape3D = $CollisionShape3D

var hp: int = 8
var defeated: bool = false
var stun_timer: float = 0.0

var _spawn_pos: Vector3 = Vector3.ZERO
var _patrol_dir: float = 1.0
var _fire_timer: float = 1.1
var _telegraph_timer: float = 0.0
var _burst_remaining: int = 0
var _burst_gap: float = 0.0
var _body_mat: StandardMaterial3D = null
var _elapsed: float = 0.0


func _ready() -> void:
	add_to_group("combat_targets")
	add_to_group("enemy_shooters")
	collision_layer = 4 # Capa 3: CombatTargets
	collision_mask = 1  # Capa 1: World
	hp = max_hp
	_spawn_pos = global_position
	_fire_timer = randf_range(0.7, fire_interval)

	if is_boss:
		visual_root.scale = Vector3(1.32, 1.32, 1.32)
		title_label.position.y = 3.15
		title_label.font_size = 54

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = body_color
	_body_mat.roughness = 0.82
	if body_mesh != null:
		body_mesh.material_override = _body_mat

	if telegraph_light != null:
		telegraph_light.light_energy = 0.0

	if title_label != null:
		title_label.outline_size = 14
		title_label.outline_modulate = Color(0.08, 0.06, 0.04, 1.0)
		title_label.visibility_range_end = 34.0 if is_boss else 24.0
		title_label.visibility_range_end_margin = 4.0
		title_label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	_refresh_label()


func _physics_process(delta: float) -> void:
	if defeated or MapManager.is_transitioning():
		return

	_elapsed += delta
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		velocity = Vector3.ZERO
		return

	var player: Node3D = _get_player()
	_process_patrol(delta)

	if player == null:
		return

	var dist: float = global_position.distance_to(player.global_position)
	if dist <= detection_range:
		var look_dir: Vector3 = player.global_position - global_position
		look_dir.y = 0.0
		if look_dir.length_squared() > 0.01:
			var target_yaw: float = atan2(-look_dir.x, -look_dir.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(1.0, delta * 9.0))

		_process_firing(delta, player)
	else:
		_telegraph_timer = 0.0
		if telegraph_light != null:
			telegraph_light.light_energy = 0.0


func _process_patrol(delta: float) -> void:
	if patrol_offset.length_squared() < 0.05:
		return
	var target_pt: Vector3 = _spawn_pos + patrol_offset if _patrol_dir > 0.0 else _spawn_pos - patrol_offset
	var to_pt: Vector3 = target_pt - global_position
	to_pt.y = 0.0
	if to_pt.length() < 0.35:
		_patrol_dir *= -1.0
		velocity = Vector3.ZERO
	else:
		var dir: Vector3 = to_pt.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		velocity.y = -9.8 if not is_on_floor() else 0.0
		move_and_slide()
		if visual_root != null:
			visual_root.position.y = absf(sin(_elapsed * 7.5)) * 0.06


func _process_firing(delta: float, player: Node3D) -> void:
	# Ráfagas activas (ej. Jefe)
	if _burst_remaining > 0:
		_burst_gap -= delta
		if _burst_gap <= 0.0:
			_fire_single_shot(player)
			_burst_remaining -= 1
			_burst_gap = 0.16
		return

	# Telegrafiado antes de disparar
	if _telegraph_timer > 0.0:
		_telegraph_timer -= delta
		if telegraph_light != null:
			telegraph_light.light_energy = 6.5
		if _telegraph_timer <= 0.0:
			if telegraph_light != null:
				telegraph_light.light_energy = 0.0
			if _has_line_of_sight(player):
				_burst_remaining = maxi(1, burst_count)
				_burst_gap = 0.0
			_fire_timer = fire_interval * randf_range(0.85, 1.15)
		return

	_fire_timer -= delta
	if _fire_timer <= 0.0 and _has_line_of_sight(player):
		_telegraph_timer = 0.32


func _has_line_of_sight(player: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return true
	var from_pt: Vector3 = global_position + Vector3(0.0, 1.3, 0.0)
	var to_pt: Vector3 = player.global_position + Vector3(0.0, 1.1, 0.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1) # World cover only
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	return hit.is_empty()


func _fire_single_shot(player: Node3D) -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	var origin: Vector3 = muzzle.global_position if muzzle != null else global_position + Vector3(0.0, 1.35, 0.0)
	var aim_target: Vector3 = player.global_position + Vector3(0.0, 1.05, 0.0)
	var dir: Vector3 = (aim_target - origin).normalized()
	# Pequeña dispersión justa para que moverse esquive los disparos
	dir = (dir + Vector3(randf_range(-0.045, 0.045), randf_range(-0.02, 0.02), randf_range(-0.045, 0.045))).normalized()

	var proj: PolombiaProjectile = PolombiaProjectile.new()
	root.add_child(proj)
	proj.global_position = origin
	proj.configure(
		"enemy_bolt",
		dir,
		shot_damage,
		shot_speed,
		detection_range + 8.0,
		0.0,
		Color(1.0, 0.24, 0.18, 1.0),
		true
	)


func apply_hit(damage: int, _ammo_id: String, is_flash: bool) -> Dictionary:
	if defeated:
		return {"hit": false, "revealed": false, "defeated": false}

	if is_flash:
		stun_timer = 2.0

	hp = maxi(0, hp - damage)
	_pulse_hit_visual()
	_refresh_label()

	if hp <= 0:
		_on_defeated()
		return {"hit": true, "revealed": false, "defeated": true}

	if is_boss:
		GameManager.post_feedback("¡Impacto al %s! (HP: %d/%d)" % [enemy_name, hp, max_hp], 1.4)
	return {"hit": true, "revealed": false, "defeated": false}


func _on_defeated() -> void:
	defeated = true
	if telegraph_light != null:
		telegraph_light.light_energy = 0.0
	if col_shape != null:
		col_shape.set_deferred("disabled", true)

	if visual_root != null:
		var tw: Tween = create_tween()
		tw.tween_property(visual_root, "rotation:x", -PI * 0.5, 0.26)
		tw.parallel().tween_property(visual_root, "position:y", 0.18, 0.26)

	_refresh_label()
	# Recarga táctica pequeña al abatir enemigos para mantener el ritmo del tiroteo
	GameManager.refill_unlocked_ammo(0.35)

	if mission_id != "":
		GameManager.advance_mission(
			mission_id,
			1,
			credibility_reward,
			"¡%s neutralizado! (+%d%% credibilidad)" % [enemy_name, credibility_reward]
		)
	else:
		GameManager.post_feedback("¡%s neutralizado!" % enemy_name, 1.8)


func _pulse_hit_visual() -> void:
	if _body_mat != null:
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(1.0, 0.9, 0.7, 1.0)
		_body_mat.emission_energy_multiplier = 1.6
		var tw: Tween = create_tween()
		tw.tween_property(_body_mat, "emission_energy_multiplier", 0.0, 0.14)
	if visual_root != null:
		var base_s: Vector3 = Vector3(1.32, 1.32, 1.32) if is_boss else Vector3.ONE
		var tw2: Tween = create_tween()
		tw2.tween_property(visual_root, "scale", base_s * Vector3(1.12, 0.9, 1.12), 0.06)
		tw2.tween_property(visual_root, "scale", base_s, 0.09)


func _refresh_label() -> void:
	if title_label == null:
		return
	if defeated:
		title_label.text = "%s\n[ABATIDO]" % enemy_name
		title_label.modulate = Color(0.5, 0.95, 0.6, 0.9)
	elif is_boss:
		title_label.text = "JEFE: %s\nHP: %d / %d" % [enemy_name.to_upper(), hp, max_hp]
		title_label.modulate = Color(1.0, 0.35, 0.25, 1.0)
	else:
		title_label.text = "%s\nHP: %d/%d" % [enemy_name, hp, max_hp]
		title_label.modulate = Color(1.0, 0.85, 0.35, 1.0)


func _get_player() -> Node3D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		return players[0] as Node3D
	return null
