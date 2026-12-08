# Poses PNG de los Personajes (`CharacterVisualRig`)

Coloca aquí los recortables PNG transparentes de las poses que vayas creando para cada personaje.
**`CharacterVisualRig` los detectará automáticamente sin modificar código.**

## Convención exacta de nombres: `<id_personaje>_<id_pose>.png`

### IDs de poses disponibles hoy en el juego
| Tecla | ID de Pose | Nombre en pantalla | Uso en misiones |
| :---: | :--- | :--- | :--- |
| **`[F]`** | `firme_patria` | **¡Firme por la Patria!** | Foto oficial en La Selva, El Éxito y Noticieros |
| **`[G]`** | `discurso` | **Discurso al Pueblo** | Emisión en vivo en Noticieros |
| **`[Z]`** | `victoria` | **Victoria Electoral** | Celebración libre en cualquier mundo |
| **`[X]`** | `inocente` | **Yo No Fui** | Pose satírica libre en cualquier mundo |

### Ejemplos de archivos que se activarán automáticamente
- `res://assets/sprites/characters/poses/el_lloron_firme_patria.png`
- `res://assets/sprites/characters/poses/burocratula_firme_patria.png`
- `res://assets/sprites/characters/poses/relojero_feliz_firme_patria.png`
- `res://assets/sprites/characters/poses/rey_carton_firme_patria.png`
- `res://assets/sprites/characters/poses/presidente_banda_firme_patria.png`

> **Nota:** Mientras un archivo de pose PNG todavía no exista, el juego ya reproduce una animación procedural de cartón + cartel 3D flotante para que todas las poses y misiones funcionen de inmediato. Cuando lleguen los `.glb`, nombra las pistas NLA como `FirmePatria`, `Discurso`, `Victoria` e `Inocente`.
