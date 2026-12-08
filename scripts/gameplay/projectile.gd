class_name PolombiaProjectile
extends Area3D
## Proyectil físico para armas de tiroteo (Pistola, Escopeta, Subfusil, Lanzagranadas),
## Sello CENSURA y disparos enemigos (is_enemy_shot = true).

var ammo_id: String = "pistola"
var damage: int = 2
var speed: float = 36.0
var max_range: float = 42.0
var splash_radius: float = 0.0
var direction: Vector3 = Vector3.FORWARD
var traveled: float = 0.0
var is_enemy_shot: bool = false
var _active: bool = true


func configure(
	p_ammo_id: String,
	p_direction: Vector3,
	p_damage: int,
	p_speed: float,
	p_max_range: float,
	p_splash_radius: float,
	p_color: Color,
	p_is_enemy_shot: bool = false
) -> void:
	ammo_id = p_ammo_id
	direction = p_direction.normalized()
	damage = p_damage
	speed = p_speed
	max_range = p_max_range
	splash_radius = p_splash_radius
	is_enemy_shot = p_is_enemy_shot

	collision_layer = 0
	if is_enemy_shot:
		collision_mask = 1 | 2 # World (1) + Player (2)
	else:
		collision_mask = 1 | 4 # World (1) + CombatTargets / Enemies (4)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var sphere_shape: SphereShape3D = SphereShape3D.new()
	sphere_shape.radius = 0.26 if (splash_radius > 0.0 or is_enemy_shot) else 0.2
	shape_node.shape = sphere_shape
	add_child(shape_node)

	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = 0.14 if not is_enemy_shot else 0.16
	sphere_mesh.height = 0.28 if not is_enemy_shot else 0.32
	mesh_node.mesh = sphere_mesh

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = p_color
	mat.emission_enabled = true
	mat.emission = p_color
	mat.emission_energy_multiplier = 1.6 if is_enemy_shot else 1.2
	mat.roughness = 0.35
	mesh_node.material_override = mat

	if is_enemy_shot:
		mesh_node.scale = Vector3(1.1, 1.1, 2.2)
	elif ammo_id == "pistola" or ammo_id == "subfusil":
		mesh_node.scale = Vector3(0.7, 0.7, 2.4)
	elif ammo_id == "escopeta":
		mesh_node.scale = Vector3(0.8, 0.8, 1.3)
	elif ammo_id == "lanzagranadas":
		mesh_node.scale = Vector3(1.55, 1.55, 1.55)
	elif ammo_id == "sello":
		mesh_node.scale = Vector3(1.5, 0.65, 1.5)
	else:
		mesh_node.scale = Vector3.ONE

	add_child(mesh_node)
	look_at_from_position(global_position, global_position + direction, Vector3.UP)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	var step: float = speed * delta
	global_position += direction * step
	if ammo_id == "lanzagranadas" or ammo_id == "sello":
		rotate_x(delta * 9.0)
	traveled += step
	if traveled >= max_range or global_position.y < -4.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if not _active:
		return
	_active = false

	if is_enemy_shot:
		if body.is_in_group("player"):
			GameManager.damage_player(damage, "¡Te alcanzó un disparo enemigo! (-%d salud)" % damage)
	elif splash_radius > 0.0:
		_apply_aoe_damage()
	elif body.has_method("apply_hit"):
		body.call("apply_hit", damage, ammo_id, false)

	_spawn_impact_burst()
	queue_free()


func _apply_aoe_damage() -> void:
	var targets: Array[Node] = get_tree().get_nodes_in_group("combat_targets")
	for node: Node in targets:
		if node is Node3D and node.has_method("apply_hit"):
			var target_node: Node3D = node as Node3D
			if global_position.distance_to(target_node.global_position + Vector3(0.0, 1.0, 0.0)) <= splash_radius:
				target_node.call("apply_hit", damage, ammo_id, false)


func _spawn_impact_burst() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	var fx: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	fx.mesh = sphere

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	if is_enemy_shot:
		mat.albedo_color = Color(1.0, 0.22, 0.18, 0.9)
	elif splash_radius > 0.0:
		mat.albedo_color = Color(1.0, 0.52, 0.12, 0.9)
	else:
		mat.albedo_color = Color(1.0, 0.88, 0.35, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx.material_override = mat

	root.add_child(fx)
	fx.global_position = global_position
	var max_scale: float = maxf(1.5, splash_radius * 1.15) if splash_radius > 0.0 else 1.4
	var tween: Tween = fx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(fx, "scale", Vector3.ONE * max_scale, 0.22)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tween.chain().tween_callback(fx.queue_free)
