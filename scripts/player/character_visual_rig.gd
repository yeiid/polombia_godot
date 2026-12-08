class_name CharacterVisualRig
extends Node3D
## Componente visual dual para personajes de Polombia: Un Pueblo Viviente.
## - Modo PNG 2.5D: recortable de cartón corrugado con doble cara, peana y sombra 3D real.
## - Modo 3D GLB/FBX (Mixamo / Blender) automático:
##   * Detecta .glb, .fbx o .gltf en `res://assets/models/characters/<id>.<ext>`
##   * Normaliza automáticamente la altura del modelo (corrige escalas cm/m de Mixamo) y apoya los pies en Y = 0
##   * Mapea clips Mixamo (incluyendo clip único `mixamo_com` / `Walking` / `Walking Left Turn`)
##   * Fuerza bucle continuo (LOOP_LINEAR) y bloquea desplazamiento horizontal de raíz (In-Place)
## - Sistema de Poses ("Firme por la Patria", "Discurso", "Victoria", "Yo No Fui") para PNG y 3D.

enum RigAnimState {
	IDLE,
	WALK,
	JUMP,
	ACTION,
	POSE,
}

@onready var glb_root: Node3D = $GlbRoot
@onready var standee_root: Node3D = $StandeeRoot
@onready var base_disc: MeshInstance3D = $StandeeRoot/BaseDisc
@onready var accent_ring: MeshInstance3D = $StandeeRoot/AccentRing
@onready var cutout_pivot: Node3D = $StandeeRoot/CutoutPivot
@onready var front_art: Sprite3D = $StandeeRoot/CutoutPivot/FrontArt
@onready var back_art: Sprite3D = $StandeeRoot/CutoutPivot/BackArt
@onready var cardboard_rim: Sprite3D = $StandeeRoot/CutoutPivot/CardboardRim
@onready var pose_banner: Label3D = $PoseBanner
@onready var fallback_cardboard: Node3D = $FallbackCardboard

var current_character: CharacterData = null
var active_pose_id: String = ""

var _using_glb: bool = false
var _anim_player: AnimationPlayer = null
var _clip_map: Dictionary = {}
var _has_rig_clips: bool = false
var _current_state: int = RigAnimState.IDLE
var _base_texture: Texture2D = null

var _proc_time: float = 0.0
var _pose_elapsed: float = 0.0
var _land_squash: float = 0.0
var _action_kick: float = 0.0
var _facing_sign: float = 1.0
var _flip_scale_x: float = 1.0


func _ready() -> void:
	if pose_banner != null:
		pose_banner.visible = false


func apply_character(data: CharacterData) -> void:
	current_character = data
	active_pose_id = ""
	if pose_banner != null:
		pose_banner.visible = false
	_clear_glb()

	if data == null:
		_show_fallback()
		return

	if data.uses_glb_now():
		var packed: PackedScene = data.load_glb_scene()
		if packed != null and _mount_glb(packed, data):
			return

	if _mount_png_standee(data):
		return

	_show_fallback()


func is_using_glb() -> bool:
	return _using_glb


func get_mode_label() -> String:
	if current_character != null:
		return current_character.get_visual_mode_label()
	return "3D GLB" if _using_glb else "PNG 2.5D"


func play_pose(pose_id: String, pose_info: Dictionary) -> void:
	active_pose_id = pose_id
	_pose_elapsed = 0.0

	if pose_banner != null:
		pose_banner.text = str(pose_info.get("shout", pose_id.to_upper()))
		pose_banner.modulate = Color.html(str(pose_info.get("color", "#facc15")))
		pose_banner.visible = true
		pose_banner.scale = Vector3.ONE * 0.4
		var tw: Tween = create_tween()
		tw.tween_property(pose_banner, "scale", Vector3.ONE * 1.12, 0.14)
		tw.tween_property(pose_banner, "scale", Vector3.ONE, 0.1)

	if not _using_glb and current_character != null:
		var pose_tex: Texture2D = current_character.load_pose_texture(pose_id)
		if pose_tex != null:
			_apply_standee_texture(pose_tex)
	elif _using_glb and _anim_player != null:
		var glb_pose_clip: String = str(_clip_map.get("pose_" + pose_id, ""))
		if glb_pose_clip != "":
			_anim_player.speed_scale = 1.0
			_anim_player.play(glb_pose_clip, 0.15)


func stop_pose() -> void:
	if active_pose_id == "":
		return
	active_pose_id = ""
	if pose_banner != null:
		pose_banner.visible = false
	if not _using_glb and _base_texture != null:
		_apply_standee_texture(_base_texture)
	elif _using_glb and _has_rig_clips:
		_transition_glb_animation(_current_state, false, true)


func trigger_action_feedback() -> void:
	_action_kick = 1.0
	if _using_glb and _has_rig_clips:
		_transition_glb_animation(RigAnimState.ACTION, false, true)


func trigger_landing_feedback() -> void:
	_land_squash = 1.0


func update_visual(
	delta: float,
	anim_state: int,
	horiz_speed: float,
	is_sprinting: bool,
	camera_global_pos: Vector3,
	move_dir: Vector3
) -> void:
	var state_changed: bool = anim_state != _current_state
	_current_state = anim_state

	if anim_state == RigAnimState.POSE:
		_pose_elapsed += delta
		if pose_banner != null and pose_banner.visible:
			pose_banner.position.y = 2.48 + sin(_pose_elapsed * 4.5) * 0.08

	if _using_glb:
		if state_changed and anim_state != RigAnimState.POSE:
			_transition_glb_animation(anim_state, is_sprinting, false)
		elif anim_state == RigAnimState.WALK and _has_rig_clips and _anim_player != null:
			_anim_player.speed_scale = 1.35 if (is_sprinting and not _clip_map.has("Run")) else 1.0
		if not _has_rig_clips:
			_animate_simple_bob(glb_root, delta, anim_state, horiz_speed)
		elif anim_state == RigAnimState.POSE and not _clip_map.has("pose_" + active_pose_id):
			_animate_simple_bob(glb_root, delta, anim_state, horiz_speed)
		else:
			glb_root.position.y = lerpf(glb_root.position.y, 0.0, minf(1.0, delta * 14.0))
			glb_root.scale = glb_root.scale.lerp(Vector3.ONE, minf(1.0, delta * 14.0))
		return

	if standee_root.visible:
		_animate_cardboard_standee(delta, anim_state, horiz_speed, is_sprinting, camera_global_pos, move_dir)
	elif fallback_cardboard.visible:
		_animate_simple_bob(fallback_cardboard, delta, anim_state, horiz_speed)


func _clear_glb() -> void:
	for child: Node in glb_root.get_children():
		child.queue_free()
	glb_root.position = Vector3.ZERO
	glb_root.scale = Vector3.ONE
	_anim_player = null
	_clip_map.clear()
	_has_rig_clips = false
	_using_glb = false


func _mount_glb(packed: PackedScene, data: CharacterData) -> bool:
	var instance: Node = packed.instantiate()
	if not (instance is Node3D):
		instance.queue_free()
		return false

	var visual_node: Node3D = instance as Node3D
	visual_node.name = "CharacterGlbInstance"
	visual_node.scale = Vector3.ONE * data.model_scale
	# Los modelos Mixamo miran hacia +Z; en Godot el frente local es -Z
	visual_node.rotation.y = PI
	glb_root.add_child(visual_node)

	if data.auto_normalize_3d_height:
		_normalize_3d_model_bounds(visual_node, data.standee_height * data.model_scale)

	glb_root.visible = true
	standee_root.visible = false
	fallback_cardboard.visible = false
	_using_glb = true

	_anim_player = _find_animation_player(visual_node)
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		visual_node.add_child(_anim_player)

	_build_animation_map(_anim_player)
	_load_external_animations(visual_node, _anim_player, data)
	if _has_rig_clips:
		_transition_glb_animation(RigAnimState.IDLE, false, true)
	return true


func _normalize_3d_model_bounds(root_3d: Node3D, desired_height: float) -> void:
	# 1. Si el modelo tiene Skeleton3D (Mixamo/Blender), medir la altura real por huesos en reposo.
	# Esto evita el bug de mallas Z-up o escaladas x0.01 antes de aplicar el Skin.
	var skel: Skeleton3D = _find_skeleton(root_3d)
	if skel != null and skel.get_bone_count() > 0:
		var sk_min_y: float = INF
		var sk_max_y: float = -INF
		var root_inv_sk: Transform3D = root_3d.global_transform.affine_inverse()
		var sk_rel: Transform3D = root_inv_sk * skel.global_transform
		for i: int in range(skel.get_bone_count()):
			var bpos: Vector3 = sk_rel * skel.get_bone_global_rest(i).origin
			sk_min_y = minf(sk_min_y, bpos.y)
			sk_max_y = maxf(sk_max_y, bpos.y)
		if is_finite(sk_max_y) and sk_max_y > 0.05:
			# En rigs humanoides Mixamo el hueso del pie/tobillo está ~0.08-0.12m sobre la suela (Y=0)
			var base_y: float = 0.0 if (sk_min_y >= -0.04 and sk_min_y <= 0.22) else sk_min_y
			var sk_height: float = sk_max_y - base_y
			if sk_height > 0.05:
				var ratio_sk: float = clampf(desired_height / sk_height, 0.005, 10.0)
				root_3d.scale *= ratio_sk
				root_3d.position.y = -base_y * ratio_sk
				return

	# 2. Para mallas estáticas sin Skeleton3D, medir por AABB de MeshInstance3D.
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root_3d, meshes)
	if meshes.is_empty():
		return

	var min_y: float = INF
	var max_y: float = -INF
	var root_inv: Transform3D = root_3d.global_transform.affine_inverse()

	for mi: MeshInstance3D in meshes:
		var aabb: AABB = mi.get_aabb()
		if aabb.size.length_squared() < 0.00001:
			continue
		var rel_xf: Transform3D = root_inv * mi.global_transform
		for i: int in range(8):
			var corner: Vector3 = rel_xf * aabb.get_endpoint(i)
			min_y = minf(min_y, corner.y)
			max_y = maxf(max_y, corner.y)

	if not is_finite(min_y) or not is_finite(max_y):
		return
	var current_h: float = max_y - min_y
	if current_h <= 0.001:
		return

	var scale_ratio: float = clampf(desired_height / current_h, 0.005, 10.0)
	root_3d.scale *= scale_ratio
	root_3d.position.y = -min_y * scale_ratio


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _collect_mesh_instances(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_mesh_instances(child, out_list)


func _mount_png_standee(data: CharacterData) -> bool:
	var tex: Texture2D = data.load_sprite_texture()
	if tex == null:
		return false

	_base_texture = tex
	_apply_standee_texture(tex)

	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = data.accent_color
	ring_mat.emission_enabled = true
	ring_mat.emission = data.accent_color
	ring_mat.emission_energy_multiplier = 0.28
	ring_mat.roughness = 0.65
	accent_ring.material_override = ring_mat

	var base_mat: StandardMaterial3D = StandardMaterial3D.new()
	base_mat.albedo_color = data.cardboard_tint
	base_mat.roughness = 0.92
	base_disc.material_override = base_mat

	glb_root.visible = false
	standee_root.visible = true
	fallback_cardboard.visible = false
	_using_glb = false
	return true


func _apply_standee_texture(tex: Texture2D) -> void:
	if current_character == null or tex == null:
		return
	var tex_h: float = maxf(64.0, float(tex.get_height()))
	var pixel_size: float = current_character.standee_height / tex_h
	var half_h: float = current_character.standee_height * 0.5 - 0.02

	front_art.texture = tex
	front_art.pixel_size = pixel_size
	front_art.position = Vector3(0.0, half_h, 0.024)

	back_art.texture = tex
	back_art.pixel_size = pixel_size
	back_art.position = Vector3(0.0, half_h, -0.024)

	cardboard_rim.texture = tex
	cardboard_rim.pixel_size = pixel_size
	cardboard_rim.position = Vector3(0.0, half_h, 0.0)
	cardboard_rim.modulate = current_character.cardboard_tint


func _show_fallback() -> void:
	glb_root.visible = false
	standee_root.visible = false
	fallback_cardboard.visible = true
	_using_glb = false


func _animate_cardboard_standee(
	delta: float,
	anim_state: int,
	horiz_speed: float,
	is_sprinting: bool,
	camera_global_pos: Vector3,
	move_dir: Vector3
) -> void:
	_proc_time += delta
	_land_squash = maxf(0.0, _land_squash - delta * 4.2)
	_action_kick = maxf(0.0, _action_kick - delta * 4.5)

	var to_cam: Vector3 = camera_global_pos - global_position
	to_cam.y = 0.0
	if to_cam.length_squared() > 0.001:
		var world_cam_yaw: float = atan2(to_cam.x, to_cam.z)
		var parent_yaw: float = 0.0
		if get_parent() is Node3D:
			parent_yaw = (get_parent() as Node3D).global_rotation.y
		var desired_local_yaw: float = wrapf(world_cam_yaw - parent_yaw, -PI, PI)
		standee_root.rotation.y = lerp_angle(standee_root.rotation.y, desired_local_yaw, minf(1.0, delta * 14.0))

		var cam_right: Vector3 = Vector3(to_cam.z, 0.0, -to_cam.x).normalized()
		var lateral: float = move_dir.dot(cam_right)
		if absf(lateral) > 0.25:
			_facing_sign = 1.0 if lateral >= 0.0 else -1.0

	_flip_scale_x = lerpf(_flip_scale_x, _facing_sign, minf(1.0, delta * 16.0))
	var flip_mag: float = maxf(0.06, absf(_flip_scale_x))
	var is_flipped: bool = _flip_scale_x < 0.0
	front_art.flip_h = is_flipped
	back_art.flip_h = not is_flipped
	cardboard_rim.flip_h = is_flipped

	var target_scale: Vector3 = Vector3.ONE
	var target_y: float = 0.04
	var target_tilt_z: float = 0.0
	var target_tilt_x: float = 0.0

	match anim_state:
		RigAnimState.POSE:
			if active_pose_id == "firme_patria":
				var snap: float = 1.0 + sin(minf(_pose_elapsed * 8.0, PI)) * 0.08
				target_scale = Vector3(0.95, 1.08 * snap, 1.0)
				target_y = 0.05
				target_tilt_x = -0.05
			elif active_pose_id == "discurso":
				var beat: float = sin(_pose_elapsed * 9.0)
				target_scale = Vector3(1.04, 1.0 + absf(beat) * 0.06, 1.0)
				target_y = 0.04 + absf(beat) * 0.08
				target_tilt_z = beat * 0.11
				target_tilt_x = 0.08
			elif active_pose_id == "victoria":
				var jump_hop: float = absf(sin(_pose_elapsed * 7.5))
				target_scale = Vector3(0.96 + jump_hop * 0.08, 1.0 + jump_hop * 0.1, 1.0)
				target_y = 0.04 + jump_hop * 0.34
				target_tilt_z = sin(_pose_elapsed * 7.5) * 0.12
			else:
				target_scale = Vector3(1.08, 0.94, 1.0)
				target_tilt_z = sin(_pose_elapsed * 12.0) * 0.14
				target_tilt_x = -0.1
		RigAnimState.JUMP:
			target_scale = Vector3(0.9, 1.12, 1.0)
			target_y = 0.08
			target_tilt_x = -0.08
		RigAnimState.ACTION:
			target_scale = Vector3(1.1, 0.93, 1.0)
			target_tilt_x = -0.14 * _action_kick
		RigAnimState.WALK:
			var freq: float = 14.5 if is_sprinting else 10.0
			var phase: float = _proc_time * freq
			var hop: float = absf(sin(phase))
			target_y = 0.04 + hop * (0.14 if is_sprinting else 0.09)
			target_tilt_z = sin(phase) * (0.09 if is_sprinting else 0.055)
			target_tilt_x = 0.06 if is_sprinting else 0.035
			target_scale = Vector3(1.0 - hop * 0.03, 1.0 + hop * 0.05, 1.0)
		_:
			var breathe: float = sin(_proc_time * 2.6) * 0.02
			target_scale = Vector3(1.0 - breathe * 0.6, 1.0 + breathe, 1.0)
			target_tilt_z = sin(_proc_time * 1.4) * 0.015

	if _land_squash > 0.0:
		target_scale.x += _land_squash * 0.14
		target_scale.y -= _land_squash * 0.14

	if _action_kick > 0.0:
		target_scale.x += _action_kick * 0.08
		target_scale.y -= _action_kick * 0.05

	cutout_pivot.position.y = lerpf(cutout_pivot.position.y, target_y, minf(1.0, delta * 18.0))
	cutout_pivot.rotation.z = lerpf(cutout_pivot.rotation.z, target_tilt_z, minf(1.0, delta * 16.0))
	cutout_pivot.rotation.x = lerpf(cutout_pivot.rotation.x, target_tilt_x, minf(1.0, delta * 16.0))

	var final_scale: Vector3 = Vector3(target_scale.x * flip_mag, target_scale.y, target_scale.z)
	cutout_pivot.scale = cutout_pivot.scale.lerp(final_scale, minf(1.0, delta * 18.0))


func _animate_simple_bob(target: Node3D, delta: float, anim_state: int, horiz_speed: float) -> void:
	_proc_time += delta
	var target_scale: Vector3 = Vector3.ONE
	var target_y: float = 0.0

	if anim_state == RigAnimState.POSE:
		var hop: float = absf(sin(_pose_elapsed * 6.5))
		target_y = hop * 0.12 if active_pose_id == "victoria" else 0.0
		target_scale = Vector3(0.96, 1.06, 0.96) if active_pose_id == "firme_patria" else Vector3(1.0 + hop * 0.04, 1.0 + hop * 0.04, 1.0)
	elif anim_state == RigAnimState.JUMP:
		target_scale = Vector3(0.92, 1.1, 0.92)
	elif anim_state == RigAnimState.ACTION:
		target_scale = Vector3(1.08, 0.94, 1.08)
	elif anim_state == RigAnimState.WALK:
		var freq: float = 13.0 if horiz_speed > 6.2 else 9.0
		var wave: float = absf(sin(_proc_time * freq))
		target_y = wave * 0.1
		target_scale = Vector3(1.0, 1.0 + wave * 0.04, 1.0)
	else:
		var breathe: float = 1.0 + sin(_proc_time * 2.5) * 0.018
		target_scale = Vector3(2.0 - breathe, breathe, 2.0 - breathe)

	target.position.y = lerpf(target.position.y, target_y, minf(1.0, delta * 15.0))
	target.scale = target.scale.lerp(target_scale, minf(1.0, delta * 15.0))


func _find_animation_player(root_node: Node) -> AnimationPlayer:
	if root_node is AnimationPlayer:
		return root_node as AnimationPlayer
	for child: Node in root_node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


func _build_animation_map(player: AnimationPlayer) -> void:
	_clip_map.clear()
	var names: PackedStringArray = player.get_animation_list()
	var valid_clips: Array[String] = []

	for anim_name: String in names:
		var lower: String = anim_name.to_lower()
		if lower == "reset" or lower == "t-pose" or lower == "tpose":
			continue
		valid_clips.append(anim_name)

		if (lower == "idle" or lower.contains("idle") or lower.contains("stand")) and not _clip_map.has("Idle"):
			_clip_map["Idle"] = anim_name
		elif (lower == "walk" or lower.contains("walk") or lower.contains("swagger")) and not _clip_map.has("Walk"):
			_clip_map["Walk"] = anim_name
		elif (lower == "run" or lower.contains("run") or lower.contains("sprint")) and not _clip_map.has("Run"):
			_clip_map["Run"] = anim_name
		elif (lower == "jump" or lower.contains("jump")) and not _clip_map.has("Jump"):
			_clip_map["Jump"] = anim_name
		elif (
			lower == "action"
			or lower.contains("action")
			or lower.contains("fire")
			or lower.contains("shoot")
			or lower.contains("attack")
		) and not _clip_map.has("Action"):
			_clip_map["Action"] = anim_name
		elif (lower.contains("firme") or lower.contains("patria") or lower.contains("salute")) and not _clip_map.has("pose_firme_patria"):
			_clip_map["pose_firme_patria"] = anim_name
		elif (lower.contains("discurso") or lower.contains("speech")) and not _clip_map.has("pose_discurso"):
			_clip_map["pose_discurso"] = anim_name
		elif (lower.contains("victoria") or lower.contains("cheer")) and not _clip_map.has("pose_victoria"):
			_clip_map["pose_victoria"] = anim_name
		elif (lower.contains("inocente") or lower.contains("shrug")) and not _clip_map.has("pose_inocente"):
			_clip_map["pose_inocente"] = anim_name

	# Si el modelo viene directo de Mixamo con un único clip (`mixamo_com`, `Armature|mixamo.com|Layer0`, etc.),
	# mapearlo automáticamente como `Walk` para que camine desde el primer momento!
	if not _clip_map.has("Walk") and valid_clips.size() >= 1:
		for candidate: String in valid_clips:
			var low: String = candidate.to_lower()
			if low.contains("mixamo") or low.contains("layer") or valid_clips.size() == 1:
				_clip_map["Walk"] = candidate
				break

	# Configurar bucle continuo (LOOP_LINEAR) y bloqueo In-Place en cualquier orientación de Armature (FBX Y-up o GLB Z-up)
	var skel_basis: Basis = Basis.IDENTITY
	var skel: Skeleton3D = _find_skeleton(glb_root)
	if skel != null:
		skel_basis = (glb_root.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized()

	for loop_key: String in ["Idle", "Walk", "Run", "Jump"]:
		if _clip_map.has(loop_key):
			var clip_name: String = str(_clip_map[loop_key])
			var anim: Animation = player.get_animation(clip_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE if loop_key == "Jump" else Animation.LOOP_LINEAR
				if loop_key == "Walk" or loop_key == "Run" or loop_key == "Jump":
					_lock_root_xz_drift(anim, skel_basis)

	_has_rig_clips = _clip_map.has("Idle") or _clip_map.has("Walk") or _clip_map.has("Jump") or _clip_map.has("Action")


func _load_external_animations(visual_node: Node3D, player: AnimationPlayer, data: CharacterData) -> void:
	var dst_skel: Skeleton3D = _find_skeleton(visual_node)
	if dst_skel == null or data == null:
		return

	var dst_skel_path: String = str(visual_node.get_path_to(dst_skel))
	var dst_skel_rel: Transform3D = _compute_local_transform_relative_to(visual_node, dst_skel)
	var dst_skel_basis: Basis = dst_skel_rel.basis.orthonormalized()
	var dst_hips_idx: int = dst_skel.find_bone("mixamorig_Hips")
	var dst_hips_rest_pos: Vector3 = dst_skel.get_bone_rest(dst_hips_idx).origin if dst_hips_idx >= 0 else Vector3.ZERO

	# Lista de slots soportados por archivos externos:
	# 1) Específico del personaje: res://assets/models/characters/animations/<id>_<slot>.(glb|fbx)
	# 2) Compartido para todos:    res://assets/models/animations/<slot>.(glb|fbx)
	var slot_defs: Array[Dictionary] = [
		{"key": "Idle", "suffix": "idle", "loop": true, "lock_root": false},
		{"key": "Walk", "suffix": "walk", "loop": true, "lock_root": true},
		{"key": "Run", "suffix": "run", "loop": true, "lock_root": true},
		{"key": "Jump", "suffix": "jump", "loop": false, "lock_root": true},
		{"key": "Action", "suffix": "action", "loop": false, "lock_root": true},
		{"key": "pose_firme_patria", "suffix": "firme_patria", "loop": false, "lock_root": true},
		{"key": "pose_discurso", "suffix": "discurso", "loop": true, "lock_root": true},
		{"key": "pose_victoria", "suffix": "victoria", "loop": true, "lock_root": true},
		{"key": "pose_inocente", "suffix": "inocente", "loop": false, "lock_root": true},
	]

	var ext_lib: AnimationLibrary = null
	if player.has_animation_library("ext"):
		ext_lib = player.get_animation_library("ext")
	else:
		ext_lib = AnimationLibrary.new()
		player.add_animation_library("ext", ext_lib)

	for slot: Dictionary in slot_defs:
		var map_key: String = str(slot["key"])
		if _clip_map.has(map_key):
			continue
		var suffix: String = str(slot["suffix"])
		var anim_path: String = _resolve_external_anim_path(data.id, suffix)
		if anim_path == "":
			continue
		var is_shared: bool = anim_path.begins_with("res://assets/models/animations/")
		var imported_anim: Animation = _extract_retargeted_animation(
			anim_path,
			dst_skel_path,
			dst_skel_rel,
			dst_skel_basis,
			dst_hips_rest_pos,
			is_shared,
			bool(slot["loop"]),
			bool(slot["lock_root"])
		)
		if imported_anim != null:
			var lib_clip_name: String = suffix
			if ext_lib.has_animation(lib_clip_name):
				ext_lib.remove_animation(lib_clip_name)
			ext_lib.add_animation(lib_clip_name, imported_anim)
			_clip_map[map_key] = "ext/" + lib_clip_name
			_has_rig_clips = true


func _resolve_external_anim_path(char_id: String, suffix: String) -> String:
	var candidates: Array[String] = [
		"res://assets/models/characters/animations/%s_%s.glb" % [char_id, suffix],
		"res://assets/models/characters/animations/%s_%s.fbx" % [char_id, suffix],
		"res://assets/models/animations/%s.glb" % suffix,
		"res://assets/models/animations/%s.fbx" % suffix,
	]
	for path: String in candidates:
		if ResourceLoader.exists(path):
			return path
	return ""


func _extract_retargeted_animation(
	anim_scene_path: String,
	dst_skel_path: String,
	dst_skel_rel: Transform3D,
	dst_skel_basis: Basis,
	dst_hips_rest_pos: Vector3,
	is_shared_fallback: bool,
	should_loop: bool,
	lock_root: bool
) -> Animation:
	var res: Resource = load(anim_scene_path)
	if not (res is PackedScene):
		return null
	var src_node: Node = (res as PackedScene).instantiate()
	if not (src_node is Node3D):
		src_node.queue_free()
		return null

	var src_root: Node3D = src_node as Node3D
	var src_ap: AnimationPlayer = _find_animation_player(src_root)
	var src_skel: Skeleton3D = _find_skeleton(src_root)
	if src_ap == null or src_skel == null:
		src_root.queue_free()
		return null

	var picked_name: String = ""
	for cname: String in src_ap.get_animation_list():
		var low: String = cname.to_lower()
		if low == "reset" or low == "t-pose" or low == "tpose":
			continue
		picked_name = cname
		break
	if picked_name == "":
		src_root.queue_free()
		return null

	var src_anim: Animation = src_ap.get_animation(picked_name)
	if src_anim == null:
		src_root.queue_free()
		return null

	var cloned: Animation = src_anim.duplicate(true) as Animation
	var src_skel_rel: Transform3D = _compute_local_transform_relative_to(src_root, src_skel)
	var dst_from_src: Transform3D = dst_skel_rel.affine_inverse() * src_skel_rel
	var rot_delta: Quaternion = dst_from_src.basis.orthonormalized().get_rotation_quaternion()
	var needs_root_convert: bool = not dst_from_src.is_equal_approx(Transform3D.IDENTITY)
	var local_up: Vector3 = (dst_skel_basis.inverse() * Vector3.UP).normalized()

	var src_hips_idx: int = src_skel.find_bone("mixamorig_Hips")
	var has_rest_ref: bool = is_shared_fallback and src_hips_idx >= 0 and dst_hips_rest_pos.length_squared() > 0.0001
	var src_hips_rest_conv: Vector3 = Vector3.ZERO
	var height_ratio: float = 1.0
	if has_rest_ref:
		var raw_src_rest: Vector3 = src_skel.get_bone_rest(src_hips_idx).origin
		src_hips_rest_conv = dst_from_src * raw_src_rest if needs_root_convert else raw_src_rest
		var src_h: float = absf(src_hips_rest_conv.dot(local_up))
		var dst_h: float = absf(dst_hips_rest_pos.dot(local_up))
		if src_h > 0.001 and dst_h > 0.001:
			height_ratio = clampf(dst_h / src_h, 0.5, 2.0)

	for t_idx: int in range(cloned.get_track_count()):
		var raw_path: String = str(cloned.track_get_path(t_idx))
		var colon_pos: int = raw_path.find(":")
		if colon_pos == -1:
			continue
		var bone_subpath: String = raw_path.substr(colon_pos + 1)
		cloned.track_set_path(t_idx, NodePath(dst_skel_path + ":" + bone_subpath))

		var is_hips: bool = bone_subpath.to_lower().contains("hips")
		if not is_hips:
			continue

		var t_type: Animation.TrackType = cloned.track_get_type(t_idx)
		var kc: int = cloned.track_get_key_count(t_idx)
		if t_type == Animation.TYPE_POSITION_3D and kc > 0:
			for k: int in range(kc):
				var v: Vector3 = cloned.track_get_key_value(t_idx, k) as Vector3
				if needs_root_convert:
					v = dst_from_src * v
				if has_rest_ref:
					# En animación compartida entre personajes de distinta estatura, mantener el
					# desplazamiento vertical relativo al reposo (incluyendo agacharse al despegar).
					var rel_from_rest: Vector3 = v - src_hips_rest_conv
					var vert_only: Vector3 = local_up * (rel_from_rest.dot(local_up) * height_ratio)
					v = dst_hips_rest_pos + vert_only
				cloned.track_set_key_value(t_idx, k, v)
		elif t_type == Animation.TYPE_ROTATION_3D and needs_root_convert:
			for k: int in range(kc):
				var qk: Quaternion = (cloned.track_get_key_value(t_idx, k) as Quaternion).normalized()
				cloned.track_set_key_value(t_idx, k, (rot_delta * qk).normalized())

	cloned.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	if lock_root:
		_lock_root_xz_drift(cloned, dst_skel_basis)

	src_root.queue_free()
	return cloned


func _compute_local_transform_relative_to(ancestor: Node3D, target: Node3D) -> Transform3D:
	var chain: Array[Node3D] = []
	var cur: Node = target
	while cur != null and cur != ancestor:
		if cur is Node3D:
			chain.append(cur as Node3D)
		cur = cur.get_parent()
	var xf: Transform3D = Transform3D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		xf = xf * chain[i].transform
	return xf


func _lock_root_xz_drift(anim: Animation, skel_basis: Basis) -> void:
	# Bloquea desplazamiento horizontal en el plano del suelo (preservando el rebote vertical)
	# y endereza giros progresivos alrededor de World UP (ej. Walking Left Turn) sin importar
	# si el modelo exportado desde Blender tiene la Armature rotada +90° en X.
	var total_len: float = maxf(0.01, anim.length)
	var local_up: Vector3 = (skel_basis.inverse() * Vector3.UP).normalized()

	for t_idx: int in range(anim.get_track_count()):
		var track_type: Animation.TrackType = anim.track_get_type(t_idx)
		var path_str: String = str(anim.track_get_path(t_idx)).to_lower()
		if not (path_str.contains("hips") or path_str.contains("root")):
			continue
		var key_count: int = anim.track_get_key_count(t_idx)
		if key_count < 2:
			continue

		if track_type == Animation.TYPE_POSITION_3D:
			var first_pos: Vector3 = anim.track_get_key_value(t_idx, 0) as Vector3
			var last_pos: Vector3 = anim.track_get_key_value(t_idx, key_count - 1) as Vector3
			var total_delta: Vector3 = last_pos - first_pos
			var horiz_delta: Vector3 = total_delta - local_up * total_delta.dot(local_up)
			if horiz_delta.length() > 0.25:
				for k: int in range(key_count):
					var v: Vector3 = anim.track_get_key_value(t_idx, k) as Vector3
					var d: Vector3 = v - first_pos
					var vertical_only: Vector3 = local_up * d.dot(local_up)
					anim.track_set_key_value(t_idx, k, first_pos + vertical_only)
		elif track_type == Animation.TYPE_ROTATION_3D:
			var q0: Quaternion = (anim.track_get_key_value(t_idx, 0) as Quaternion).normalized()
			var q_last: Quaternion = (anim.track_get_key_value(t_idx, key_count - 1) as Quaternion).normalized()
			var fwd0: Vector3 = (skel_basis * Basis(q0)).z
			var fwd_last: Vector3 = (skel_basis * Basis(q_last)).z
			var yaw0: float = atan2(fwd0.x, fwd0.z)
			var yaw_last: float = atan2(fwd_last.x, fwd_last.z)
			var delta_yaw: float = wrapf(yaw_last - yaw0, -PI, PI)
			if absf(delta_yaw) > 0.22:
				for k: int in range(key_count):
					var kt: float = anim.track_get_key_time(t_idx, k)
					var frac: float = clampf(kt / total_len, 0.0, 1.0)
					var qk: Quaternion = (anim.track_get_key_value(t_idx, k) as Quaternion).normalized()
					var counter: Quaternion = Quaternion(local_up, -delta_yaw * frac)
					anim.track_set_key_value(t_idx, k, (counter * qk).normalized())


func _transition_glb_animation(next_state: int, is_sprinting: bool, force_restart: bool) -> void:
	if not _has_rig_clips or _anim_player == null:
		return

	var clip_name: String = ""
	var speed_scale: float = 1.0
	var pause_at_start: bool = false
	var restart_clip: bool = force_restart

	match next_state:
		RigAnimState.IDLE:
			if _clip_map.has("Idle"):
				clip_name = str(_clip_map["Idle"])
			elif _clip_map.has("Walk"):
				clip_name = str(_clip_map["Walk"])
				pause_at_start = true
		RigAnimState.WALK:
			if is_sprinting and _clip_map.has("Run"):
				clip_name = str(_clip_map.get("Run", ""))
			else:
				clip_name = str(_clip_map.get("Walk", _clip_map.get("Run", "")))
				if is_sprinting:
					speed_scale = 1.35
		RigAnimState.JUMP:
			clip_name = str(_clip_map.get("Jump", _clip_map.get("Walk", "")))
			if _clip_map.has("Jump"):
				restart_clip = true
		RigAnimState.ACTION:
			clip_name = str(_clip_map.get("Action", _clip_map.get("Idle", _clip_map.get("Walk", ""))))
			speed_scale = 1.15

	if clip_name == "":
		return
	if pause_at_start:
		_anim_player.play(clip_name, 0.12)
		_anim_player.seek(0.0, true)
		_anim_player.pause()
		return

	_anim_player.speed_scale = speed_scale
	if restart_clip or _anim_player.current_animation != clip_name or not _anim_player.is_playing():
		_anim_player.play(clip_name, 0.12 if next_state == RigAnimState.JUMP else 0.16)
