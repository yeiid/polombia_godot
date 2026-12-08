class_name CharacterData
extends Resource
## Definición tipada de un personaje jugable de Polombia: Un Pueblo Viviente.
## Soporta transición automática desde recortables PNG 2.5D (incluyendo PNGs de poses)
## hacia modelos 3D (.glb, .fbx o .gltf) exportados desde Mixamo / Blender.

const POSES_BASE_DIR: String = "res://assets/sprites/characters/poses"

@export var id: String = ""
@export var display_name: String = ""
@export var role: String = ""
@export_multiline var quote: String = ""
@export_multiline var bio: String = ""

@export_group("Visuales (PNG 2.5D -> 3D GLB/FBX)")
@export_file("*.png", "*.webp") var sprite_path: String = ""
@export_file("*.glb", "*.fbx", "*.gltf", "*.tscn") var glb_path: String = ""
@export var prefer_glb: bool = true
@export_range(1.2, 2.8, 0.05) var standee_height: float = 1.95
@export_range(0.5, 2.0, 0.05) var model_scale: float = 1.0
@export var auto_normalize_3d_height: bool = true
@export var cardboard_tint: Color = Color(0.62, 0.47, 0.31, 1.0)
@export var accent_color: Color = Color(0.98, 0.8, 0.08, 1.0)

@export_group("Estadísticas Jugables")
@export_range(0.75, 1.4, 0.01) var speed_multiplier: float = 1.0
@export_range(0.6, 1.3, 0.01) var reload_multiplier: float = 1.0
@export_range(0.85, 1.3, 0.01) var jump_multiplier: float = 1.0
@export_range(80, 160, 5) var max_health: int = 100


func resolve_3d_model_path() -> String:
	if glb_path == "":
		return ""
	if ResourceLoader.exists(glb_path):
		return glb_path
	# Aceptar automáticamente .fbx o .gltf con el mismo nombre base que .glb
	var base: String = glb_path.get_basename()
	for ext: String in [".glb", ".fbx", ".gltf", ".tscn"]:
		var candidate: String = base + ext
		if ResourceLoader.exists(candidate):
			return candidate
	return ""


func has_glb_model() -> bool:
	return resolve_3d_model_path() != ""


func uses_glb_now() -> bool:
	return prefer_glb and has_glb_model()


func get_visual_mode_label() -> String:
	if not uses_glb_now():
		return "PNG 2.5D"
	var resolved: String = resolve_3d_model_path()
	return "3D %s" % resolved.get_extension().to_upper()


func load_sprite_texture() -> Texture2D:
	if sprite_path != "" and ResourceLoader.exists(sprite_path):
		var res: Resource = load(sprite_path)
		if res is Texture2D:
			return res as Texture2D
	return null


func get_pose_sprite_path(pose_id: String) -> String:
	if id == "" or pose_id == "":
		return ""
	return "%s/%s_%s.png" % [POSES_BASE_DIR, id, pose_id]


func has_pose_texture(pose_id: String) -> bool:
	var path: String = get_pose_sprite_path(pose_id)
	return path != "" and ResourceLoader.exists(path)


func load_pose_texture(pose_id: String) -> Texture2D:
	var path: String = get_pose_sprite_path(pose_id)
	if path != "" and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	return null


func load_glb_scene() -> PackedScene:
	var resolved: String = resolve_3d_model_path()
	if resolved != "":
		var res: Resource = load(resolved)
		if res is PackedScene:
			return res as PackedScene
	return null
