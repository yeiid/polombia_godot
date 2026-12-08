# Modelos 3D y Animaciones de Personajes Jugables (`.glb` o `.fbx`)

Esta carpeta está conectada automáticamente con `CharacterVisualRig` y `CharacterData` (`res://data/characters/`).
Puedes colocar archivos **`.glb`** (desde Blender sin compresión Draco) **o `.fbx`** (directo desde Mixamo), sin cambiar nada de código.

## Estado actual de los 5 personajes

| # | Personaje | ID interno | Modelo base (`Walk`) | Animación de Salto (`Jump`) | Estado hoy |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 1 | **El de la Banda** | `presidente_banda` | `presidente_banda.glb` | `animations/presidente_banda_jump.glb` | ✅ **3D GLB + Salto propio** |
| 2 | **El Burocrátula** | `burocratula` | `burocratula.glb` | Compartido (`assets/models/animations/jump.glb`) | ✅ **3D GLB + Salto compartido** |
| 3 | **El Rey del Cartón** | `rey_carton` | `rey_carton.glb` | `animations/rey_carton_jump.glb` | ✅ **3D GLB + Salto propio** |
| 4 | **El Llorón** | `el_lloron` | `el_lloron.fbx` | `animations/el_lloron_jump.fbx` | ✅ **3D FBX + Salto propio** |
| 5 | **El Optimizador** | `relojero_feliz` | `relojero_feliz.glb` / `.fbx` | `animations/relojero_feliz_jump.fbx` (o compartido) | ⏳ **PNG 2.5D** (pendiente 3D) |

## Animaciones externas automáticas (¡sin tener que combinar en Blender!)

`CharacterVisualRig` carga y retargetea automáticamente clips externos (incluso mezclando `.fbx` de Mixamo sobre un modelo `.glb` de Blender):

1. **Específico por personaje (prioridad 1)**:
   `res://assets/models/characters/animations/<id>_<accion>.glb` o `.fbx`
2. **Compartido para todos los personajes Mixamo (respaldo automático)**:
   `res://assets/models/animations/<accion>.glb` o `.fbx`

### Sufijos de `<accion>` soportados
| Sufijo | Uso en el juego | Ejemplo específico | Ejemplo compartido |
| :--- | :--- | :--- | :--- |
| `jump` | Saltar (`Espacio`) | `burocratula_jump.fbx` | `animations/jump.glb` ✅ |
| `idle` | Quieto respirando | `el_lloron_idle.fbx` | `animations/idle.fbx` |
| `walk` | Caminar (`WASD`) | `el_lloron_walk.fbx` | `animations/walk.fbx` |
| `run` | Correr (`Shift`) | `el_lloron_run.fbx` | `animations/run.fbx` ✅ |
| `action` | Disparar / Usar herramienta | `el_lloron_action.fbx` | `animations/action.fbx` ✅ |
| `firme_patria` | Pose `[F]` Firme por la Patria | `el_lloron_firme_patria.fbx` | `animations/firme_patria.fbx` |
| `discurso` | Pose `[G]` Discurso en Vivo | `el_lloron_discurso.fbx` | `animations/discurso.fbx` |
| `victoria` | Pose `[Z]` Victoria Electoral | `el_lloron_victoria.fbx` | `animations/victoria.fbx` ✅ |
| `inocente` | Pose `[X]` Yo No Fui | `el_lloron_inocente.fbx` | `animations/inocente.fbx` |

## Qué hace `CharacterVisualRig` automáticamente
1. **Un solo clip de Mixamo (`mixamo_com` / `Walking Left Turn`)**: se asigna automáticamente a `Walk` con bucle continuo (`LOOP_LINEAR`).
2. **Retargeting `FBX ↔ GLB` automático**: convierte unidades (cm ↔ m) y rotación de `Armature` (+90° X de Blender) para que un `.fbx` descargado directo de Mixamo funcione sin deformaciones sobre un `.glb` exportado de Blender.
3. **Altura y pies en `Y = 0`**: mide el esqueleto `Skeleton3D` en reposo y normaliza cada personaje a su estatura oficial.
4. **Bloqueo In-Place**: elimina automáticamente desplazamientos horizontales (ej. el avance de `Running Jump` o el giro de `Walking Left Turn`) manteniendo el salto vertical y las piernas en el sitio.
