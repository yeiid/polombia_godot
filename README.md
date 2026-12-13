# Polombia: Un Pueblo Viviente

**Yeifran Hernandez Presenta** · *Obra de Ficción Satírica*

Videojuego 3D de sátira política con estética de **diorama de cartón corrugado**, construido en **Godot 4.7.2** (GDScript tipado).

![Póster Oficial](assets/marketing/polombia_poster.jpg)

## Características principales

- **5 personajes jugables** con rig dual automático (**PNG 2.5D ↔ 3D GLB/FBX Mixamo**):
  - **El Llorón** (`el_lloron`) — 3D FBX + animaciones 3D (`Walk`, `Run`, `Jump`, `Action`, `Victoria`)
  - **El Burocrátula** (`burocratula`) — 3D GLB + animaciones 3D
  - **El Rey del Cartón** (`rey_carton`) — 3D GLB + animaciones 3D
  - **El de la Banda** (`presidente_banda`) — 3D GLB + animaciones 3D
  - **El Optimizador** (`relojero_feliz`) — PNG 2.5D (listo para 3D)
- **3 mundos con misiones y portales físicos**:
  1. **La Selva** (`exploration`): Cámara-Escáner, 4 minas, 3 evidencias, 3 especies de flora y pose *Firme por la Patria*.
  2. **El Éxito de Cartagena** (`shootout`): Tiroteo en tercera persona con 4 armas (*Pistola Traumática*, *Escopeta*, *Subfusil*, *Lanzagranadas*), enemigos, jefe *Capitán Hora 16*, botiquines y cobertura.
  3. **Estudio de Noticieros** (`studio`): Flash y Sello oficial con transmisión en vivo.
- **Sistema de Poses**: `[F]` Firme por la Patria · `[G]` Discurso al Pueblo · `[Z]` Victoria Electoral · `[X]` Yo No Fui.
- **Retargeting 3D automático (`FBX ↔ GLB`)**: normalización de altura por `Skeleton3D`, conversión cm/m y bloqueo *In-Place* automático en `CharacterVisualRig`.

## Estructura del proyecto

- `assets/models/characters/` — Modelos base `.glb`/`.fbx` y `animations/<id>_<accion>.(glb|fbx)`
- `assets/models/animations/` — Animaciones compartidas (`jump.glb`, `run.fbx`, `action.fbx`, `victoria.fbx`)
- `assets/models/npcs/` — Modelos 3D de NPCs (`hombre_tramite_waving.fbx`)
- `data/characters/` & `data/worlds/` — Recursos tipados `.tres` (`CharacterData`, `WorldData`, `MissionData`)
- `scenes/` & `scripts/` — Menú principal responsive, HUD contextual, menú de pausa (`ESC`), mundos y controlador del jugador
- `docs/DIRECCION_PROYECTO.md` — Documento de dirección y buenas prácticas
- `docs/GOOGLE_PLAY_GUIA.md` — Guía de instalación Android y publicación en Google Play

## Ejecutar localmente

1. Abre el proyecto con **Godot 4.7.2+** (`project.godot`).
2. Presiona **F5** para iniciar desde el Menú Principal (`scenes/ui/main_menu.tscn`).

## Compilar para Android / Google Play

Incluye controles táctiles automáticos ([`MobileControls`](scripts/ui/mobile_controls.gd)), orientación horizontal (`SENSOR_LANDSCAPE`) y texturas `ETC2/ASTC`:

```bash
./scripts/tools/export_android.sh both
```

Consulta [docs/GOOGLE_PLAY_GUIA.md](docs/GOOGLE_PLAY_GUIA.md) para el paso a paso completo.
