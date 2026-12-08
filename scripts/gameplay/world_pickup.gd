class_name WorldPickup
extends Area3D
## Caja táctica recogible en el mapa: desbloqueo de armas (Escopeta, Subfusil, Lanzagranadas),
## Botiquín de Cartón (+salud) o Caja de Munición. Se recoge al caminar encima o con [E].

@export_enum("weapon", "medkit", "ammo") var pickup_type: String = "weapon"
@export var weapon_id: String = "escopeta"
@export var amount: int = 35
@export var display_title: String = "Caja de Armamento"
@export var mission_id: String = ""
@export var credibility_reward: int = 8

@onready var crate_mesh: MeshInstance3D = $CrateVisual
@onready var glow_light: OmniLight3D = $GlowLight
@onready var label_node: Label3D = $Label

var collected: bool = false
var _elapsed: float = 0.0
var _base_y: float = 0.65


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("world_pickups")
	collision_layer = 8 # Interactables
	collision_mask = 2  # Player
	if crate_mesh != null:
		_base_y = crate_mesh.position.y
	body_entered.connect(_on_body_entered)
	_apply_visual_style()


func _process(delta: float) -> void:
	if collected:
		return
	_elapsed += delta
	if crate_mesh != null:
		crate_mesh.position.y = _base_y + sin(_elapsed * 2.8) * 0.1
		crate_mesh.rotation.y += delta * 1.35


func _apply_visual_style() -> void:
	var col: Color = Color(0.98, 0.72, 0.12, 1.0)
	if pickup_type == "medkit":
		col = Color(0.2, 0.88, 0.46, 1.0)
	elif pickup_type == "ammo":
		col = Color(0.25, 0.72, 0.98, 1.0)

	if crate_mesh != null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.45
		mat.roughness = 0.45
		crate_mesh.material_override = mat

	if glow_light != null:
		glow_light.light_color = col

	if label_node != null:
		label_node.outline_size = 14
		label_node.outline_modulate = Color(0.08, 0.06, 0.04, 1.0)
		label_node.visibility_range_end = 20.0
		label_node.visibility_range_end_margin = 3.0
		label_node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if pickup_type == "weapon":
			label_node.text = "ARMA: %s\n[CAMINA O PULSA E]" % display_title.to_upper()
		elif pickup_type == "medkit":
			label_node.text = "%s (+%d SALUD)" % [display_title.to_upper(), amount]
		else:
			label_node.text = "%s (+MUNICIÓN)" % display_title.to_upper()
		label_node.modulate = col


func get_interact_prompt() -> String:
	if collected:
		return ""
	return "[E] Recoger %s" % display_title


func interact(_player: Node3D) -> void:
	_collect()


func _on_body_entered(body: Node3D) -> void:
	if not collected and body.is_in_group("player"):
		_collect()


func _collect() -> void:
	if collected:
		return
	collected = true

	var msg: String = ""
	if pickup_type == "weapon":
		GameManager.unlock_weapon(weapon_id, true)
		var cfg: Dictionary = GameManager.get_ammo_config(weapon_id)
		msg = "¡Arma equipada: %s!" % str(cfg.get("name", display_title))
	elif pickup_type == "medkit":
		GameManager.heal_player(amount)
		msg = "¡%s recogido! (+%d salud)" % [display_title, amount]
	else:
		GameManager.refill_unlocked_ammo(1.25)
		msg = "¡%s recogida! Munición recargada." % display_title

	if mission_id != "":
		GameManager.advance_mission(mission_id, 1, credibility_reward, msg)
	else:
		GameManager.post_feedback(msg, 2.4)

	visible = false
	set_deferred("monitoring", false)
	if label_node != null:
		label_node.visible = false
