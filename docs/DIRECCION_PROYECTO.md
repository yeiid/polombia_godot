# Dirección y Arquitectura del Proyecto — Polombia: Un Pueblo Viviente (Godot 4)

**Yeifran Hernandez Presenta · Obra de Ficción Satírica**

Este documento establece la **arquitectura, buenas prácticas, gestión por mundo, arsenal de tiroteo, sistema de poses y pipeline de personajes (PNG 2.5D → `.glb`)**.

---

## 1. Estructura de Carpetas (Buenas Prácticas Godot 4)

```text
res://
├── assets/
│   ├── data/                  # Catálogos JSON (municion.json, personajes.json)
│   ├── marketing/             # Póster oficial (polombia_poster.jpg)
│   ├── models/
│   │   └── characters/        # Futuros .glb jugables (swap automático)
│   ├── personajes/            # Imágenes fuente originales (.jpeg intactos)
│   └── sprites/
│       └── characters/        # Recortables PNG transparentes 1024x1024
│           └── poses/         # Recortables PNG de poses (<id>_<pose>.png)
├── data/
│   ├── characters/            # 5 recursos tipados CharacterData (.tres)
│   └── worlds/                # 3 recursos tipados WorldData (.tres)
├── docs/
│   └── DIRECCION_PROYECTO.md  # Este documento maestro
├── scenes/
│   ├── player/                # player.tscn + character_visual_rig.tscn
│   ├── ui/                    # main_menu.tscn, hud.tscn, pause_menu.tscn
│   └── world/                 # level_selva.tscn, level_exito.tscn, level_noticiero.tscn,
│                              # enemy_shooter.tscn, world_pickup.tscn, pose_mission_zone.tscn,
│                              # level_portal.tscn, combat_target.tscn, interactable_item.tscn, landmine_hazard.tscn
└── scripts/
    ├── autoload/              # CharacterRegistry, MapManager, GameManager
    ├── gameplay/              # enemy_shooter.gd, world_pickup.gd, pose_mission_zone.gd,
    │                          # level_portal.gd, projectile.gd, world_mission_controller.gd, ...
    ├── player/                # player_controller.gd, character_visual_rig.gd
    ├── resources/             # character_data.gd, world_data.gd, mission_data.gd
    └── ui/                    # main_menu.gd, hud.gd, pause_menu.gd
```

---

## 2. Funcionalidades Eliminadas / Simplificadas (Cero Ruido)
- Eliminado el falso dash `Q` ("3 pasos adelante") y el botón redundante `V` (`camera_reset`).
- Cámara simplificada a 2 modos claros con `[C]`: **Amplia** (exploración) y **Hombro** (tiroteo/puntería), más órbita con **Clic Derecho** y zoom con rueda.
- Eliminados los botones redundantes de cambio de mundo en el HUD: la navegación de mapas vive en el **Menú Principal**, el **Menú de Pausa `[ESC]`** y los **Portales físicos (`LevelPortal`)**.
- Arsenal **contextual por mundo**: cada mundo carga únicamente las herramientas o armas que pertenecen a su jugabilidad.

---

## 3. Diseño de los 3 Mundos (4 Misiones por Mundo)

| Orden | ID | Modo | Arsenal / Herramientas | Misiones (4) |
| :---: | :--- | :--- | :--- | :--- |
| **1** | `selva` | `exploration` | Cámara-Escáner `[CLIC]` + Poses | 1) 4 minas quiebra-patas `[E]` · 2) 3 evidencias Obra 0% · 3) 3 flora nativa · 4) Pose **¡Firme por la Patria!** frente al cartel `[F]` |
| **2** | `exito` | `shootout` | `[1]` Pistola Traumática 9mm, `[2]` Escopeta de Goma (5 postas), `[3]` Subfusil Hora 16 (automático), `[4]` Lanzagranadas AoE | 1) Recoger Escopeta y Subfusil · 2) Abatir 5 atracadores armados activos (`EnemyShooter`) · 3) Derrotar al Jefe **Capitán Hora 16** · 4) Pose **¡Firme por la Patria!** en el Muelle `[F]` |
| **3** | `noticiero` | `studio` | `[1]` Flash de Cámara + `[2]` Sello CENSURA + Poses | 1) Sabotear teleprompter y encuestas `[E]` · 2) Exponer panel y dron oculto · 3) Capturar pauta y guiones · 4) Pose en vivo frente a la pantalla `[F/G]` |

---

## 4. Sistema de Poses del Personaje (`CharacterVisualRig`)
Disponible en los 3 mundos mediante teclado o botones rápidos en el HUD:
- **`[F]`** `firme_patria` — **¡Firme por la Patria!**
- **`[G]`** `discurso` — **Discurso al Pueblo**
- **`[Z]`** `victoria` — **Victoria Electoral**
- **`[X]`** `inocente` — **Yo No Fui**

### Integración automática de tus nuevas poses
1. **Mientras trabajamos con PNG:** guarda cada pose transparente como `res://assets/sprites/characters/poses/<id_personaje>_<id_pose>.png` (ej. `el_lloron_firme_patria.png`). `CharacterVisualRig` la cargará automáticamente al pulsar la tecla.
2. **Cuando lleguen los `.glb`:** coloca `res://assets/models/characters/<id_personaje>.glb` (sin Draco) con pistas NLA `Idle`, `Walk`, `Jump`, `Action` y opcionalmente `FirmePatria`, `Discurso`, `Victoria`, `Inocente`.
