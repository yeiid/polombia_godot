# Assets 3D de Polombia (Godot 4.7+)

## Flujo oficial de personajes (PNG 2.5D -> GLB 3D)
Los **5 personajes jugables** ya están integrados y jugables usando sus recortables PNG transparentes en `res://assets/sprites/characters/` mediante `CharacterVisualRig`.

Cuando lleguen los modelos `.glb` definitivos, colócalos en `res://assets/models/characters/` (consulta `res://assets/models/characters/README.md` para ver los nombres exactos). El sistema hace el cambio de PNG 2.5D a rig 3D `.glb` **automáticamente sin editar código**.

## Modelos legacy / de prueba en esta carpeta
- `Xbot.glb`: Esqueleto Mixamo base de referencia.
- `personaje.glb` / `personaje33.glb`: Mallas estáticas PBR de pruebas previas (sin Draco).

> Nota: Exporta siempre desde Blender como `.glb` con compresión **Draco desactivada** y pistas NLA nombradas `Idle`, `Walk`, `Jump`, `Action` (y opcional `Run`).
