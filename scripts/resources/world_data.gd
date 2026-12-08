class_name WorldData
extends Resource
## Definición completa de un mapa/mundo gestionado por MapManager.
## Define modo de jugabilidad (exploración, tiroteo o estudio), arsenal disponible,
## orden de campaña, escena .tscn, siguiente destino y lista de misiones.

@export var id: String = ""
@export var order_index: int = 1
@export var display_name: String = ""
@export var short_name: String = ""
@export var subtitle: String = ""
@export_multiline var description: String = ""
@export_file("*.tscn") var scene_path: String = ""
@export var next_world_id: String = ""
@export var theme_color: Color = Color(0.98, 0.8, 0.08, 1.0)

@export_group("Jugabilidad del Mundo")
@export_enum("exploration", "shootout", "studio") var world_mode: String = "exploration"
@export var available_weapons: Array[String] = ["flash"]
@export var unlocked_weapons_start: Array[String] = ["flash"]
@export var allow_poses: bool = true

@export_group("Misiones")
@export var missions: Array[MissionData] = []


func build_runtime_missions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for mission: MissionData in missions:
		if mission != null:
			result.append(mission.to_runtime_dict())
	return result


func is_shootout() -> bool:
	return world_mode == "shootout"
