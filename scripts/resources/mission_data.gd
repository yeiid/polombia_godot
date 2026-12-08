class_name MissionData
extends Resource
## Definición de una misión individual perteneciente a un mapa (WorldData).

@export var id: String = ""
@export var title: String = "Misión"
@export_multiline var description: String = ""
@export_range(1, 50, 1) var target_count: int = 1
@export var credibility_reward: int = 8
@export var xp_reward: int = 25


func to_runtime_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"description": description,
		"current": 0,
		"target": maxi(1, target_count),
		"credibility_reward": credibility_reward,
		"xp_reward": xp_reward,
		"completed": false,
	}
