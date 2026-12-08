class_name InteractableNode
extends Area3D
## Elemento interactivo de misión: evidencias, flora nativa (La Selva),
## evidencia de redes / sátira operativa (El Éxito) o consolas de TV (Noticieros).
## Se activa con [E] al acercarse o fotografiándolo con [1] Flash si allow_flash_capture = true.

@export var item_title: String = "Evidencia"
@export var action_verb: String = "Registrar"
@export var completion_message: String = "Evidencia documentada."
@export var mission_id: String = ""
@export var credibility_reward: int = 8
@export var allow_flash_capture: bool = true
@export var hide_visual_on_complete: bool = false

var completed: bool = false

var _visual_node: Node3D = null
var _label_node: Label3D = null
var _base_y: float = 0.0
var _elapsed: float = 0.0


func _ready() -> void:
	add_to_group("interactables")
	collision_layer = 8 # Capa 4: Interactables
	collision_mask = 0
	_visual_node = get_node_or_null("Visual") as Node3D
	_label_node = get_node_or_null("Label") as Label3D
	if _label_node != null:
		_label_node.outline_size = 14
		_label_node.outline_modulate = Color(0.08, 0.06, 0.04, 1.0)
		_label_node.visibility_range_end = 18.0
		_label_node.visibility_range_end_margin = 3.0
		_label_node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if _visual_node != null:
		_base_y = _visual_node.position.y
	_refresh_label()


func _process(delta: float) -> void:
	if completed:
		return
	_elapsed += delta
	if _visual_node != null and allow_flash_capture:
		_visual_node.position.y = _base_y + sin(_elapsed * 2.2) * 0.06


func get_interact_prompt() -> String:
	if completed:
		return ""
	var click_hint: String = " o [CLIC]" if allow_flash_capture else ""
	return "[E]%s — %s: %s" % [click_hint, action_verb, item_title]


func capture_with_flash() -> bool:
	if completed or not allow_flash_capture:
		return false
	_complete()
	return true


func interact(_player: Node3D) -> void:
	if completed:
		return
	_complete()


func _complete() -> void:
	completed = true
	if hide_visual_on_complete and _visual_node != null:
		_visual_node.visible = false
	elif _visual_node != null:
		var tween: Tween = create_tween()
		tween.tween_property(_visual_node, "scale", Vector3.ONE * 1.18, 0.14)
		tween.tween_property(_visual_node, "scale", Vector3.ONE, 0.14)

	_refresh_label()
	if mission_id != "":
		GameManager.advance_mission(
			mission_id,
			1,
			credibility_reward,
			"%s (+%d%% credibilidad)" % [completion_message, credibility_reward]
		)
	else:
		GameManager.post_feedback(completion_message, 2.5)


func _refresh_label() -> void:
	if _label_node == null:
		return
	if completed:
		_label_node.text = "%s\n[LISTO]" % item_title
		_label_node.modulate = Color(0.4, 0.95, 0.55)
	else:
		_label_node.text = "%s\n[%s]" % [item_title, action_verb.to_upper()]
