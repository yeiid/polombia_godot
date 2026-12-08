extends Node
## Autoload que centraliza el registro de personajes jugables (CharacterData).
## Mantiene una única fuente de verdad para Menú Principal, Menú de Pausa, HUD y Player.

const CHARACTER_PATHS: Array[String] = [
	"res://data/characters/el_lloron.tres",
	"res://data/characters/burocratula.tres",
	"res://data/characters/relojero_feliz.tres",
	"res://data/characters/rey_carton.tres",
	"res://data/characters/presidente_banda.tres",
]

var _characters: Array[CharacterData] = []
var _by_id: Dictionary = {}


func _ready() -> void:
	_load_characters()


func _load_characters() -> void:
	_characters.clear()
	_by_id.clear()

	for path: String in CHARACTER_PATHS:
		if not ResourceLoader.exists(path):
			push_warning("CharacterRegistry: No se encontró el recurso '%s'." % path)
			continue
		var res: Resource = load(path)
		if res is CharacterData:
			var data: CharacterData = res as CharacterData
			if data.id == "":
				continue
			_characters.append(data)
			_by_id[data.id] = data


func get_all_characters() -> Array[CharacterData]:
	return _characters.duplicate()


func get_character(character_id: String) -> CharacterData:
	if _by_id.has(character_id):
		return _by_id[character_id] as CharacterData
	return get_default_character()


func has_character(character_id: String) -> bool:
	return _by_id.has(character_id)


func get_default_character() -> CharacterData:
	if not _characters.is_empty():
		return _characters[0]
	return null


func get_glb_ready_count() -> int:
	var count: int = 0
	for data: CharacterData in _characters:
		if data.uses_glb_now():
			count += 1
	return count
