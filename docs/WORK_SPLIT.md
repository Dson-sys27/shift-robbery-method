# Reparto del trabajo — 6 bloques

El proyecto se divide en **6 bloques de trabajo, uno por persona**. Todos trabajamos con un asistente de IA,
así que el reparto se basa en una regla: **cada bloque es dueño de sus carpetas, y una IA solo edita las
carpetas de su propio bloque.** Los bloques se comunican mediante los contratos de la sección 3, no
editando el código de otros.

Lee antes [`AGENTS.md`](../AGENTS.md). Las dudas de diseño se resuelven en el [GDD](GDD_SHIFT_Methods_for_Robbery.md).

## 1. Bloques

Los responsables aún no están asignados; el equipo los rellenará.

| # | Bloque | Responsable | Carpetas propias |
|---|---|---|---|
| 1 | **Flujo de partida, Invest y objetos** | — | `Scripts/core/`, `Scripts/items/`, `Resources/items/`, `Scenes/phases/invest*` |
| 2 | **Cuadrícula, turnos y jugador** | — | `Scripts/grid/`, `Scripts/turns/`, `Scripts/player/`, `Scenes/player/`, `Scenes/phases/heist*` |
| 3 | **Guardias y seguridad** | Daniel | `Scripts/security/`, `Scenes/security/` (guardias, cámaras, láseres) |
| 4 | **Generación de niveles y salas** | — | `Scripts/level/`, `Scenes/rooms/<localización>/`, `Resources/tilesets/` |
| 5 | **Fase Search, HUD y menús** | Samuel | `Scripts/ui/`, `Scenes/ui/`, `Scenes/phases/search*`, `Scenes/phases/menu*`, `Localization/` |
| 6 | **Arte y audio** | — | `Textures/`, `Audio/`, tabla de licencias de `AGENTS.md` |

### 1 · Flujo de partida, Invest y objetos
- Ciclo de `RunManager`: días, dinero, semilla (GDD 4.1, 5.7).
- Fase **Invest**: menú con un número fijo de objetos, compra y huecos limitados por robo (GDD 5.4, 5.6).
- Datos de objetos como `Resource` (`ItemData`): precio, tipo, consumible o reutilizable (GDD P39, P88, P90).
- Guardado y carga a mitad de run (GDD 12.4, P93).
- Integración: sustituye las fases provisionales a medida que los demás bloques entregan sus escenas.

### 2 · Cuadrícula, turnos y jugador
- Cuadrícula isométrica, conversión casilla ↔ mundo, casillas transitables; pathfinding con `AStarGrid2D` (GDD 5.8, P92).
- `TurnManager`: orden de turnos, puntos de acción, cola de actores (GDD P74, P75).
- Jugador en cuadrícula en 4 direcciones: moverse, robar (0..N turnos por objeto), usar objetos y llegar a una salida (GDD 5.1.2).
- Es dueño del esqueleto de la escena del **Heist**, donde se juntan salas, guardias y HUD.
- Decide cómo se migra el prototipo actual en tiempo real (`Scripts/player.gd`, `Scenes/main.tscn`).

### 3 · Guardias y seguridad
- Guardias con estados: patrulla, alerta, persecución e inmovilizado; la captura llama a `RunManager.fail_run()` (GDD 5.1.2, 5.8, P77, P78).
- Visión: radio de los guardias y conos de las cámaras por casillas, bloqueados por muros; láseres (GDD 5.2, P38, P76).
- Escalada cuanto más dura el robo (GDD P81).
- Registra los errores (ser visto, huellas, ruido…) en `RunManager.run_log` y define cómo se evalúan (GDD 5.1.3, 5.3, P79, P80, P95).
- Puede reutilizar las ideas de A* y deambular del NPC perseguidor actual.

### 4 · Generación de niveles y salas
- Salas hechas a mano como `PackedScene` con marcadores de conexión, unidas al azar con la semilla de la run (GDD 7.1, 7.3, P87).
- Puntos de aparición de guardias, cámaras, botín, entrada y salidas dentro de cada sala.
- El tamaño del mapa y el número de obstáculos crecen con los días (GDD 5.7).
- Tres localizaciones: Banco, Museo y Casino, cada una con sus salas (GDD 7.2, P91).
- Puede partir del trabajo actual de `TerrainGenerator`.

### 5 · Fase Search, HUD y menús
- **Search**: inspección libre del nivel, todo visible, trazado de rutas (GDD 5.1.1, P86, P75).
- HUD del Heist: turno, botín, objetos equipados, capas de visión y ruido (GDD 9.2, P60).
- Pantallas de resultado del robo, game over, fin de run, menú principal y opciones (GDD 9.1, P35, P61).
- Traducción ES/EN con tablas de traducción; todo texto visible pasa por `tr()` (GDD 1.3).

### 6 · Arte y audio
- Tileset y decorado para **Banco, Museo y Casino**; jugador y **guardias** en 4 direcciones; cámaras, láseres,
  botín, iconos de los objetos de Invest e interfaz (GDD 10, P92, P96).
- Sonido para cada acción (GDD 11, 5.3) y música.
- Mantiene al día la tabla de licencias de assets.
- Entrega pronto versiones provisionales (aunque sean tiles de colores) para que el arte nunca bloquee a los demás.

## 2. Archivos compartidos (con cuidado)

Estos archivos son de todos. Haz pull justo antes, cambia lo mínimo, haz push justo después y dilo en el
mensaje del commit.

| Archivo | Quién lo cambia |
|---|---|
| `project.godot` (autoloads, acciones de input, ajustes) | Cualquiera, un cambio cada vez |
| `Scripts/core/run_manager.gd`, `run_log.gd` | Bloque 1; los demás piden los cambios de API |
| `AGENTS.md`, `docs/WORK_SPLIT.md` | Cualquiera, solo para actualizar estado o normas acordadas por el equipo |
| `docs/GDD_*.md` | Solo la sección 16.3 (supuestos), salvo que el equipo decida otra cosa |

## 3. Contratos entre bloques

Hay que acordar estas interfaces pronto. El dueño las escribe primero (aunque sea vacías) para que los demás
puedan programar contra ellas.

| Contrato | Dueño | Lo usan | Forma (primer borrador) |
|---|---|---|---|
| API de cuadrícula | 2 | 3, 4, 5 | `LevelGrid`: `cell_to_world()`, `world_to_cell()`, `is_walkable(cell)`, `blocks_vision(cell)` |
| Actores por turnos | 2 | 3 | Los actores implementan `take_turn() -> void` (con `await`); `TurnManager` emite `turn_started(actor)` y `round_finished(round)` |
| Formato de sala | 4 | 2, 3, 5 | Escena de sala con `TileMapLayer`s + grupos de `Marker2D`: `connector`, `spawn_guard`, `spawn_camera`, `loot`, `exit`, `entrance` |
| Detección → errores | 3 | 1, 5 | `RunManager.run_log.add_error(id, weight)`; la captura llama a `RunManager.fail_run()` |
| Botín | 2 | 1, 5 | `RunManager.run_log.add_loot(value)` al robar un objeto |
| Objetos | 1 | 2, 5 | Recursos `ItemData`; los objetos equipados los expone `RunManager` |
| Escenas de fase | 1 | todos | Se registran en `RunManager.PHASE_SCENES`; las escenas nunca llaman a `change_scene_*` |
| Especificaciones de arte | 6 | 2, 3, 4, 5 | Tamaño de tile, tamaño de sprite y nombres de animación, acordados en la sección 9 de `AGENTS.md` |

Para cambiar un contrato que no es tuyo: pídeselo a su dueño (a través de tu persona) o añade una fila en la sección 5.

## 4. Primer hito — prototipo mínimo (GDD 14.2)

Una sala, turnos en cuadrícula, un guardia con visión, robar un objeto, escapar y mostrar un resultado simple.

| # | Aportación |
|---|---|
| 1 | El flujo va Search → Heist → Invest con escenas reales donde las haya; Invest con 2–3 objetos fijos |
| 2 | Cuadrícula + `TurnManager` + jugador moviéndose en 4 direcciones, robando un objeto y saliendo |
| 3 | Un guardia que patrulla con radio de visión; ser visto registra un error y ser capturado acaba la run |
| 4 | Una sala hecha a mano en el formato acordado, cargada en la escena del Heist |
| 5 | Pantalla de Search que muestra la sala, HUD mínimo del Heist y pantalla de resultado |
| 6 | Tiles provisionales y un sprite de guardia en 4 direcciones al tamaño acordado |

## 5. Peticiones entre bloques

Cuando tu trabajo necesite un cambio en otro bloque, añade una fila aquí en vez de editar su código.

| De | Para | Petición | Estado |
|---|---|---|---|
| David | Bloque 2 | El prototipo usa `Scripts/singleton/casino_grid.gd` como rejilla y movimiento por habitaciones (no por celdas); hace falta el `TurnManager` real y el contrato `LevelGrid` | Enviado |
| David | Bloque 3 | Prototipo de NPC con alertas de objetos, grafo de salas y visión en `Scenes/npcs/stalker.gd`; integrar con los guardias reales y cerrar P77/P78 | Enviado |
| David | Bloque 4 | Generación 100% procedural en `Scripts/singleton/casino_grid.gd`; revisar curación de salas y presupuesto de seguridad (P87) | Enviado |
| David | Bloque 4 | Patrones nuevos del TileSet (muros frontales, puertas, esquinas), crecimiento del mapa por día y filas de tragaperras en `game_manager.gd`, `casino_grid.gd` y `terrain_generator.gd`; mover a la generación real cuando exista | Enviado |
| David | Bloque 4 | Muros de sala en capa base, puertas solo en borde sur, tragaperras 1×2 y separación entre salas; requiere validación visual en Godot antes de subir | Enviado |
| David | Bloque 4 | Generación por rejilla de huecos: salas cuadradas de 7–20, 1–4 puertas de 2 celdas, pasillos rectos y muros con la gramática de `map_preset.txt` (S12, S17–S19); `map_preset.txt` es solo referencia de estilo | Integrado en main |
| David | Bloque 4 | Tablero cuadrado de salas fijas 5×5: crecimiento por número de salas, pasillos de 1 celda, movimiento por habitaciones, spawns en centros de salas distintas y cámara fija de mapa completo (S12, S14, S16, S18-S21) | Integrado en main |
| David | Bloque 2/3/4 | Salas duplicadas (14→30), cámara de seguimiento con zoom fijo, mesas de recarga en esquinas inferiores, turnos de 3 pasos (Mayús termina) con varios NPC (S22-S25) | Enviado |
| David | Bloque 5 | HUD provisional `SCORE: <puntos>` en `Scripts/ui/hud.gd` y `Scenes/ui/hud.tscn` (fuente Micro 5, señal `bounty_changed`); sustituirlo por el HUD real del Heist (turno, botín, objetos, P60) y compartir la fuente | Integrado (S37) |
| David | Bloque 2/3/4 | E activa solo el prop interactivo más cercano de la sala (GameManager). Las mesas de recarga ya no se spawnean (escena conservada) y la tragaperras consume 1 movimiento del turno; encajarlo con el `TurnManager` y las acciones del Heist (S26, S27) | Enviado |
| David | Bloque 1 | El récord (mayor dinero alcanzado) se calcula en el menú provisional con `RunManager.money_changed` y `HighScore`; el guardado real (12.4 / P93) debe asumir el récord y la partida guardada | Enviado |
| Daniel (Bloque 3) | David | Para tener el hito jugable he tocado tu prototipo: `stalker.gd` (captura, `check_player()` tras cada paso, búsqueda al perder de vista, RNG por NPC), `game_manager.gd` (`notify_player_moved()`, `_on_player_captured()`, semilla por NPC) y `player.gd` (avisa tras cada paso). Revísalo; el guardia real irá en `Scripts/security/` (S28–S30) | Enviado |
| Daniel (Bloque 3) | Bloque 5 | `SecurityOverlay` dibuja provisionalmente el indicador de turno (centro arriba) y `ERRORS: n (peso)` bajo el `SCORE`; pasarlos al HUD real del Heist (P60) cuando exista (S31) | Integrado (S37) |
| Daniel (Bloque 3) | Bloque 6 | El jugador y los guardias usan el mismo sprite (Adam); hace falta un sprite de guardia distinto en 4 direcciones. Mientras tanto el overlay pone un anillo verde bajo el jugador (S31) | Enviado |
| David | Bloque 5 | El menú provisional muestra el récord desde `user://high_score.cfg`; llevarlo al menú real cuando exista | Integrado (S38) |
| David | Bloque 1/5 | Prototipo de tienda "mercado negro" (rama `feat/shop-black-market`): `HabilidadData` + 3 recursos en `Resources/skills/`, `CartaHabilidad` y `TiendaUI` en `Scenes/ui/`. Se abre cada 3 días con F1; gasta `GameManager.total_bounty` (acumulado de la racha/run, S32). Precios x10. Integrar en la fase INVEST real cuando contadores estén unificados | Maqueta visual integrada en `invest_phase.tscn` para F5 (S38) |
| Samuel (Bloque 5) | Bloque 1 / 3 / David | Integrados fase Search, HUD del Heist (capas `[V]`/`[N]`/`[R]`, botón `Pasar turno` y `SongCasino.mp3`), Menú Principal rediseñado, Opciones, Pausa, `HeistResult` (`EXIT`+`E`), `GameOver`, `RunEnd`, maqueta visual `invest_phase.tscn` (`SongShop.mp3`), fuentes `Pixelify Sans` + `Jersey 10` y `Localization/translations.csv` ES/EN (`S33–S39`) | Enviado |
| Daniel (Bloque 3) | David | He tocado `game_manager.gd` (guardias por día, cámaras, detectores y refuerzos, S43–S46), `casino_grid.gd` (`get_room_cells()`) y `slot_machine.gd`: "Que suertudo" usaba `mini()` y dejaba la probabilidad en 0 (ahora `minf()`), y se podía repetir la tirada con E durante la animación. Revísalo al integrar `board-layout-tests` | Enviado |
| Daniel (Bloque 3) | Bloque 5 | He tocado Search (visión por salas, recuento y aviso de ruta con cámaras y detectores), la capa `[V]`, el desglose de `HeistResult`, las instrucciones del menú y `translations.csv` (S41–S45). Revisar que encaja con el estilo de la interfaz | Enviado |
| Daniel (Bloque 3) | Bloque 6 | Faltan sprites 16×16 de cámara de seguridad y detector de movimiento (encendido y apagado); de momento son formas dibujadas por `SecurityOverlay` | Enviado |
| Álvaro (Bloque 6) | David / Bloque 5 | Añadido reproductor `_outcome_sfx` (bus `SFX`) en `Scripts/singleton/game_manager.gd` para reproducir `SoundWin.mp3` al escapar victorioso (`escape_heist()` / `RUN_END`) y `SoundLose.mp3` al ser capturado (`_on_player_captured()` / `GAME_OVER`) sin cortarse al cambiar de escena (S48) | Enviado |
| David | Bloque 2/4 | Generación de tablero inspirada en el ejemplo de `Scenes/scenario/casino.tscn`: salas fusionadas 2x1/1x2/3x1/1x3 y gramática de muros de pasillos, presupuesto +10% y esquinas superiores de pasillos corregidas (S40). Movimiento por guías de slot para jugador y NPC, sin pintar las guías (S49). Pendiente de revisión visual F6/F1 y de confirmar las formas exactas de las salas | Enviado (rama `board-layout-tests`) |
| David | Bloque 3 (Daniel) | He tocado `Scenes/npcs/stalker.gd` para que el guardia avance una guía por paso (S49), conservando `check_player()`, visión, captura e investigación por sala. Revisar cuando se integre la seguridad definitiva | Aviso a Daniel |
| David | Bloque 5 (Samuel) | `Scripts/phases/search_phase.gd` y `Scripts/ui/heist_tactical_layers.gd` siguen trazando rutas por salas (`find_room_path`); con S41 el heist se mueve por guías. Actualizar la ruta y el cálculo de pasos/turnos cuando se unifiquen | Pendiente (P86) |
| Daniel (Bloque 3) | David / Bloque 5 | Sobre `board-layout-tests`: las reglas de seguridad y las rutas de Search pasan de salas a tramos (`zone_*` en `casino_grid.gd`, S50). Corrige los turnos estimados de Search y la captura a distancia en salas grandes. Se retiran `find_guide_path()` y `get_room_guide_near()`, sustituidas por `find_zone_path()` | Hecho por Daniel (integrado junto con `board-layout-tests`) |
| Álvaro (Bloque 6) | Bloque 3 / 4 / 5 / David | Añadido `cameraSprite.png` en cámaras, arcos `metal_detector_arch.png` en puertas entre salas (`MotionDetector.setup_doorway`), salas con jarrones rompibles para `day > 4` (0–2 salas, `BreakablePotRoom`), salas decoradas con `Textures/Casino Elements/` (`CasinoDecor`), clips de 1 s de `SoundCameraAlert.mp3` y `SoundPlayerNoise3.mp3` en `GameManager` y soporte en `SecurityOverlay`, `SearchPhase`, `HeistTacticalLayers`, `HeistResult` y `translations.csv` (S53–S55) | Enviado |
| Álvaro (Bloque 6) | Bloque 1 / 2 / 3 / 5 / David | Ajustada decoración a bordes/esquinas con los 4 sprites de casino (S55), añadidos tesoros menores (`MinorTreasure`, S56), 1 caja fuerte principal por nivel con apertura silenciosa en 2 turnos `[E]` o instantánea ruidosa `[F]` (`SafeTreasure`, S57) y catálogo `ShopCatalog` con 10 objetos tácticos usables en partida desde el HUD o `[1]`–`[3]` conectado a `InvestPhase` y `TiendaUI` (S58) | Enviado |
| Samuel (Bloque 5) | Bloque 1 / 3 / 6 | **Caja fuerte obligatoria** (`[F]` con ruido = **1 turno**), **penalización `-5 %`/peso (máx. `-35 %`)**, **Alerta Alta con captura inmediata** (`3.0`/`2.0`/`1.0`), **5 Antes tipo Balatro + Infinito exponencial**, **cámaras de 1 tramo** (fijo + 1 vecino rotativo), título `SHIFT ROBBERY METHOD`, fuente `Jersey 25`, iconos propios, pasillos con bucles, tragaperras día 3+, y adornos de casino ampliados (`cocktail_table`, `atm_machine`, cuadros, alfombras de pasillo y postes VIP) (S58–S65) | Enviado |
| Álvaro (Bloque 6) | Bloque 1 / 3 / 5 | Tienda ampliada a **21 ítems** (**14 objetos activos + 7 mejoras permanentes de run**) con 11 sprites pixel-art propios de `32×32` en `Textures/Icons/`, estantería de 4 cartas en `InvestPhase` (objetos + mejoras permanentes), soporte de 4 huecos `[1]`–`[4]` y efectos integrados en `GameManager`, `RunLog`, `SafeTreasure`, `MinorTreasure`, `BreakablePotRoom`, `StalkerNpc`, `SecurityDevice`, `HUD` y `SearchPhase` (S66) | Pendiente de prueba F5/F6 en Godot |

## 6. Limpieza pendiente (no borrar sin su dueño)

Cosas que hoy **no usa nada** del proyecto. No se han borrado para no perder trabajo de nadie: su dueño decide
si se borran, se mueven o se van a usar. Al resolver una, márcala como hecha o quita la fila.

| Qué | Por qué parece sin uso | Subido por | Propuesta | Estado |
|---|---|---|---|---|
| `Scenes/casino.tscn` | Escena antigua; `main.tscn` usa `Scenes/scenario/casino.tscn` | Daniel, David | Borrar si nadie la necesita | Pendiente |
| `Resources/museo_tileset.tres` | Solo lo usa `Scenes/casino.tscn` | Daniel, David | Borrar junto con la escena anterior, o guardarlo para el Museo (Bloque 4/6) | Pendiente |
| `Textures/Interiors/` (Modern Interiors) | Solo lo usa `museo_tileset.tres`; licencia **solo no comercial** | Daniel | Quitarlo si se borra el tileset (Bloque 6) | Pendiente |
| `Textures/Characters/Alex_*`, `Amelia_*`, `Bob_*` | Ninguna escena los usa (solo `Adam`) | Daniel | Borrarlos o usarlos como sprites provisionales de guardia (Bloque 6) | Pendiente |
| `GameManager`: estados `improvising` y `end_match`, `next_stage()`, `exp_mult` / `get_new_exp_mult()` | Nadie los lee ni los llama | David | Quitar al fusionar `GameManager` con `RunManager` | Pendiente |
| `GameManager.map_size` | Duplicado de `TerrainGenerator.map_size` | David | Dejar una sola fuente | Pendiente |
| `StalkerNpc.set_spawn_cell()`, `player.set_cell()` | Funciones "de compatibilidad" sin llamadas | David | Quitar cuando el guardia real sustituya al prototipo | Pendiente |
| `InteractivePref`: `collision_state`, `S_M_STATE`, `trigger_area`, `sprites` y las señales del `Area2D` | Desde que el alcance va por salas (`player_in_range()`) no se usan | David | Quitar y quitar el `Area2D` de `slot_machine.tscn` y `refill_table.tscn` | Pendiente |
| `print()` sueltos (14), p. ej. `print(str(GameManager.bounty))` en `slot_machine.gd` | Mensajes de depuración | Varios | Ponerlos detrás de una constante de depuración o `print_verbose()` | Pendiente |
