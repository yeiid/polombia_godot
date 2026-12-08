class_name CombatTarget
extends StaticBody3D
## Blanco recortable de cartón para misiones de tiroteo (El Éxito) y estudio de TV (Noticieros).
## Soporta enemigos invisibles que deben revelarse primero con [1] Flash.

@export var target_name: String = "Recortable Satírico"
@export var max_hp: int = 4
@export var is_invisible: bool = false
@export var mission_id: String = ""
@export var credibility_reward: int = 8
@export var respawn_seconds: float = 0.0

var hp: int = 4
var revealed_timer: float = 0.0
var stun_timer: float = 0.0
var defeated: bool = false

var _board_node: Node3D = null
var _ghost_node: Node3D = null
var _label_node: Label3D = null
var _respawn_timer: float = 0.0
var _elapsed: float = 0.0


func _ready() -> void:
	add_to_group("combat_targets")
	collision_layer = 4 # Capa 3: CombatTargets
	collision_mask = 0
	hp = max_hp

	_board_node = get_node_or_null("Board") as Node3D
	_ghost_node = get_node_or_null("GhostSilhouette") as Node3D
	_label_node = get_node_or_null("TitleLabel") as Label3D
	if _label_node != null:
		_label_node.outline_size = 14
		_label_node.outline_modulate = Color(0.08, 0.06, 0.04, 1.0)
		_label_node.visibility_range_end = 24.0
		_label_node.visibility_range_end_margin = 4.0
		_label_node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	_refresh_visibility()
	_refresh_label()


func _process(delta: float) -> void:
	_elapsed += delta

	if defeated:
		if respawn_seconds > 0.0:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				_respawn()
		return

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)

	if revealed_timer > 0.0:
		revealed_timer = maxf(0.0, revealed_timer - delta)
		if revealed_timer == 0.0 and is_invisible:
			_refresh_visibility()
			_refresh_label()

	if _ghost_node != null and _ghost_node.visible:
		_ghost_node.position.y = 1.0 + sin(_elapsed * 2.5) * 0.09
		_ghost_node.rotation.y = sin(_elapsed * 1.1) * 0.22


func can_be_hit_by_projectile() -> bool:
	if defeated:
		return false
	if is_invisible and revealed_timer <= 0.0:
		return false
	return true


func apply_hit(damage: int, _ammo_id: String, is_flash: bool) -> Dictionary:
	if defeated:
		return {"hit": false, "revealed": false, "defeated": false}

	if not is_flash and is_invisible and revealed_timer <= 0.0:
		GameManager.post_feedback("¡%s está oculto! Usa [1] Flash para revelarlo." % target_name, 2.0)
		return {"hit": false, "revealed": false, "defeated": false}

	var revealed_now: bool = false
	if is_flash and is_invisible:
		revealed_now = revealed_timer <= 0.0
		revealed_timer = 6.0
		stun_timer = 2.0
		_refresh_visibility()

	hp = maxi(0, hp - damage)
	_pulse_hit_visual()
	_refresh_label()

	if hp <= 0:
		_on_defeated()
		return {"hit": true, "revealed": revealed_now, "defeated": true}

	if revealed_now:
		GameManager.post_feedback("¡%s revelado con Flash! (HP: %d/%d)" % [target_name, hp, max_hp], 2.2)
	else:
		GameManager.post_feedback("Impacto en %s (HP: %d/%d)" % [target_name, hp, max_hp], 1.6)

	return {"hit": true, "revealed": revealed_now, "defeated": false}


func _on_defeated() -> void:
	defeated = true
	_respawn_timer = respawn_seconds
	var col: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", true)
	if _ghost_node != null:
		_ghost_node.visible = false

	# Se abate como recortable de cartón
	if _board_node != null:
		var tween: Tween = create_tween()
		tween.tween_property(_board_node, "rotation:x", -PI * 0.5, 0.25)
		tween.parallel().tween_property(_board_node, "position:y", 0.22, 0.25)

	if mission_id != "":
		GameManager.advance_mission(
			mission_id,
			1,
			credibility_reward,
			"¡%s abatido! (+%d%% credibilidad)" % [target_name, credibility_reward]
		)
	else:
		GameManager.post_feedback("¡%s abatido!" % target_name, 2.0)


func _respawn() -> void:
	defeated = false
	hp = max_hp
	revealed_timer = 0.0
	stun_timer = 0.0
	var col: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", false)
	if _board_node != null:
		_board_node.rotation.x = 0.0
		_board_node.position.y = 1.05
	_refresh_visibility()
	_refresh_label()


func _refresh_visibility() -> void:
	var show_solid: bool = (not is_invisible) or (revealed_timer > 0.0)
	if _board_node != null:
		_board_node.visible = show_solid
	if _ghost_node != null:
		_ghost_node.visible = is_invisible and not show_solid and not defeated


func _refresh_label() -> void:
	if _label_node == null:
		return
	if defeated:
		_label_node.text = "%s\n[ABATIDO]" % target_name
	elif is_invisible and revealed_timer <= 0.0:
		_label_node.text = "??? [USAR 1: FLASH]"
	else:
		_label_node.text = "%s\nHP: %d/%d" % [target_name, hp, max_hp]


func _pulse_hit_visual() -> void:
	if _board_node == null:
		return
	var tween: Tween = create_tween()
	tween.tween_property(_board_node, "scale", Vector3(1.12, 0.92, 1.12), 0.07)
	tween.tween_property(_board_node, "scale", Vector3.ONE, 0.1)
