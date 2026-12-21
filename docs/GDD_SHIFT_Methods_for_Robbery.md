# SHIFT: Methods for Robbery — Game Design Document

| Campo | Valor |
|---|---|
| **Versión** | 0.6 |
| **Fecha** | 2026-12-02 |
| **Equipo** | ✅ Hugo, Daniel, Sam, Samuel, Álvaro y David (6 personas) |
| **Roles** | ❓ P94 |
| **Estado** | Borrador |

> **Leyenda:** ✅ = definido por ti. ❓ **Pn** = hueco pendiente. 💡 = propuesta mía a validar. ⚠️ = asunción mía a partir de tus respuestas: confírmala o corrígela.

---

## 1. Visión general

### 1.1 Logline
Estudia la escena, ejecuta el golpe por turnos e invierte lo robado: un juego casual de sigilo táctico en pixel art isométrico donde cada día robas más, el botín se invierte en objetos y un solo fallo te manda al principio.

### 1.2 Resumen ejecutivo
*SHIFT: Methods for Robbery* es un juego 2D en pixel art con perspectiva isométrica. Cada día se divide en tres fases: **Search** (inspeccionar y planificar), **Heist** (robo por turnos, estilo tactics) e **Invest** (un menú donde gastar el dinero robado en objetos). Una partida dura de **5 a 9 días**, con robos de dificultad creciente en un **Banco, un Museo o un Casino**, y el objetivo es **acumular el mayor dinero posible para el último día**. Si pierdes, empiezas de nuevo.

### 1.3 Ficha técnica rápida

| Aspecto | Detalle |
|---|---|
| **Género** | ✅ Tactics, Roguelike, Estrategia |
| **Plataformas** | ✅ PC |
| **Motor / lenguaje** | ✅ Godot 4.7.2 / GDScript |
| **Perspectiva** | ✅ 2D pixel art isométrico, sprites de 16×16 |
| **Modos** | ❓ P4 (⚠️ un jugador) |
| **Idiomas** | ✅ Inglés y español |
| **Tono** | ✅ Casual |
| **Duración** | Partida de 5–9 días ✅. Duración en tiempo ❓ P5 |
| **Clasificación** | ❓ P6 |
| **Lanzamiento objetivo** | ❓ P7 |

### 1.4 Referencias e inspiraciones
❓ P8

### 1.5 Propuesta de valor única (USP)
- ✅ Tres fases con identidad propia: planificar, ejecutar e invertir.
- ✅ Sigilo por turnos con información totalmente visible: gana quien planifica mejor.
- ✅ Presión creciente: cuanto más te demoras en un nivel, más difícil se pone.
- ❓ P9

---

## 2. Concepto y pilares de diseño

### 2.1 Concepto central
Ser un ladrón metódico: lo tienes todo a la vista y el reto es trazar el mejor plan y ejecutarlo sin errores.

### 2.2 Pilares de diseño
❓ P10. 💡 Propuesta:

| Pilar | Descripción | Cómo se refleja |
|---|---|---|
| 💡 Información total, decisión difícil | Todo es visible; el reto es planificar | Search sin ocultar nada, rutas trazables |
| 💡 Riesgo vs. recompensa | Más tiempo = más botín, pero más peligro | Escalada por turnos |
| 💡 Cada error cuenta | Errores con distinto peso | Sistema de errores (❓ P95) |

### 2.3 Experiencia objetivo
✅ Casual. ❓ P10 (emociones concretas).

### 2.4 Lo que el juego NO es ✅
- Sin combate directo (solo inmovilizar con objetos).
- Sin mejoras permanentes del personaje.
- Sin venta de botín ni de información.
- Sin narrativa profunda ni personajes con personalidad.
- ❓ P11 (más exclusiones de alcance).

---

## 3. Público objetivo y mercado
❓ P12 (perfil), P8 (competencia).

---

## 4. Gameplay

### 4.1 Core loop
```
Día N → SEARCH (inspeccionar y trazar ruta) → HEIST (turnos) → Dinero
      → INVEST (menú: comprar objetos) → Día N+1
      ✖ Captura = pierdes la partida y empiezas de nuevo
```

### 4.2 Loops secundarios
- ✅ Entre días: dinero → Invest → objetos para el siguiente robo.
- ⚠️ Sin mejoras permanentes (✅ P44), cada partida empieza de cero. ❓ P13 (¿algún desbloqueo entre partidas?).

### 4.3 Objetivos del jugador
- **Corto plazo:** robar los objetos que quieras (todos opcionales ✅) y salir.
- **Medio plazo:** acumular dinero y elegir bien qué comprar.
- ✅ **Largo plazo:** acumular el mayor dinero posible para el último día (5–9 días).

### 4.4 Condiciones de victoria y derrota
- ✅ **Derrota:** ser capturado = pierdes la partida y empiezas de nuevo.
- ✅ **Resultado de un robo:** binario; dentro del éxito hay un umbral según el dinero robado. ❓ P82, P83.
- ✅ **Límites de dinero con plazo:** existen metas de dinero con plazos, pero **no son gastos y el dinero no se pierde** al vencer el plazo. ❓ P89 (qué ocurre entonces y cómo se relaciona con el umbral de éxito).
- ✅ **Objetivo final:** mayor dinero posible al llegar al último día. ❓ P85.

### 4.5 Flujo de una partida típica
1. Se presenta el robo del día (❓ P16).
2. **Search:** inspección libre; el jugador decide cuándo avanzar ✅.
3. **Heist:** por turnos hasta salir o ser capturado ✅.
4. **Invest** (menú ✅): se compra entre un número fijo de objetos ✅.
5. Siguiente día; tras el último, fin de partida (❓ P85).

### 4.6 Controles
✅ PC. ⚠️ Teclado y ratón (ideal para tactics por turnos). ❓ P17 (confirmar, ¿mando?).

### 4.7 Cámara
❓ P18 (⚠️ cámara fija o con desplazamiento libre; al ser mapa grande en Search conviene poder moverla).

---

## 5. Mecánicas y sistemas

### 5.1 Mecánicas principales

#### 5.1.1 Fase SEARCH
- ✅ Inspección de cámaras, objetivos, guardias, láseres, objetos de mejora, etc.
- ✅ Sin límite de tiempo, energía ni acciones; el jugador decide cuándo avanzar.
- ✅ Toda la información es visible.
- ✅ No se puede fallar.
- ✅ Sin registro de hallazgos: se apoya en la memoria del jugador.
- ✅ Puede trazar líneas de ruta.
- ❓ P86 (¿qué aporta inspeccionar? ¿las rutas persisten en Heist? ¿son obligatorias o guía?).
- ❓ P75 (¿patrullas y giros de cámara previsualizables?).

#### 5.1.2 Fase HEIST
- ✅ Por turnos, estilo tactics.
- ✅ Sin límite de turnos, pero cuanto más se alarga, más guardias o guardias más poderosos. ❓ P81.
- ✅ Todos los objetivos opcionales.
- ✅ Robar un objeto cuesta entre 0 y varios turnos según su valor.
- ✅ Sin límite de peso ni de cantidad de botín.
- ✅ No se puede abortar: hay que llegar a una **salida**, aunque no hayas robado todo. ❓ P84.
- ✅ Los objetos del equipo son limitados por robo (ver 5.4). 
- ✅ Movimiento y animaciones en **4 ejes** (ver 10). ⚠️ En cuadrícula isométrica, sin diagonales. ❓ P92.
- ❓ P74 (casillas, puntos de acción, costes) · P75 (orden de turnos y patrullas).

**Detección y captura ✅**

| Evento | Efecto |
|---|---|
| Ser **visto** por un guardia | Penaliza **un poco** ❓ P77 |
| Ser **capturado** por un guardia | **Pierdes la partida** ❓ P78 |
| **Dejar pistas/huellas** | Error **grave**, menos que ser visto |
| **Romper el escenario** | Error ❓ P80 |

> ⚠️ Jerarquía interpretada: **Captura > Ser visto > Dejar huellas > Otros**. Tus respuestas P32/P34 se contradicen en el orden de "visto" y "huellas"; ❓ P82 confírmalo.

#### 5.1.3 Errores y resultado del robo
- ✅ La fase Investigate **se ha eliminado** (v0.4). La fase entre robos es **Invest** (ver 5.6).
- ✅ Cada error tiene un valor distinto.
- ✅ Resultado binario; umbral dentro del éxito según el dinero robado.
- ✅ Los errores de Search no cuentan.
- ✅ **Los errores penalizan más a medida que avanzan los días** (ver 5.7).
- ❓ **P95:** sin Investigate, ¿cuándo y cómo se evalúan los errores y se muestra el resultado (al salir del Heist, en tiempo real, al inicio de Invest)?
- ❓ P82 (¿se puede fracasar sin ser capturado?), P83 (¿qué es el umbral?), P35 (presentación), P37 (notoriedad entre días).

### 5.2 Obstáculos y amenazas
| Elemento | Comportamiento | Estado |
|---|---|---|
| ✅ Cámaras | Cono de visión ❓ P76 | Parcial |
| ✅ Guardias | Radio de visión, se mueven por el mapa ❓ P75/P76 | Parcial |
| Láseres | ❓ P38 | Pendiente |
| Otros | ❓ P38 | Pendiente |

### 5.3 Sonido y pistas
- ✅ Cada acción genera una pista de sonido. ❓ P79 (¿mecánica que alerta guardias o feedback?), P80 (huellas y borrado).

### 5.4 Objetos y equipo
- ✅ Objetos de mejora hallables en la escena y comprables en Invest.
- ✅ Objetos que **inmovilizan** guardias (Invest).
- ✅ Los objetos **varían según su tipo** (no todos funcionan igual).
- ✅ **Almacén ilimitado** de objetos comprados, pero **solo se puede llevar un número limitado a cada robo**.
- ✅ **Sin mejoras permanentes** del personaje.
- ❓ P39 (lista de objetos: *a determinar*).
- ❓ P88 (¿cuántos huecos de equipo por robo? ¿fijo o aumenta? ¿qué objetos son consumibles y cuáles reutilizables?).

### 5.5 Economía
| Recurso | Fuente | Sumidero |
|---|---|---|
| Dinero | ✅ Botín robado, con **valor fijo** por objeto | ✅ Solo la fase Invest (no hay otros gastos ni venta) |

- ✅ Existen límites de dinero con plazo que no restan dinero. ❓ P89.
- ⚠️ La tensión central: el dinero es la puntuación final, pero también se gasta. ❓ P85.

### 5.6 Fase INVEST (compra de objetos)
- ✅ Es la tercera fase del día, después del Heist, y es un **menú**.
- ✅ Tiene un **número fijo** de objetos a comprar. ❓ P90 (¿mismos objetos siempre, sorteados por día, se reponen, se puede repetir compra, el precio sube por día?).
- ✅ No se vende nada. ✅ No hay mejoras permanentes.
- ⚠️ Al ser un menú, no hace falta personaje de vendedor.

### 5.7 Estructura de días y dificultad ✅
- **5–9 días** por partida. ❓ P85 (¿aleatorio, fijo o elegible?).
- La dificultad crece por: **tamaño del mapa**, **número de obstáculos** y **mayor penalización de los errores**.
- Dentro de un nivel, además, empeora cuanto más tiempo pasa (✅ 5.1.2).

### 5.8 Inteligencia artificial
- 💡 Guardias con estados: Patrulla / Alerta / Persecución (❓ P77) / Inmovilizado.
- 💡 Navegación sobre cuadrícula con `AStarGrid2D`.

### 5.9 Multijugador
❓ P4

---

## 6. Narrativa y personajes ✅

- **Narrativa mínima:** como mucho una presentación inicial que explique la temática.
- **Personajes:** sin personalidad; son diseños en pixel art 2D.
- **Tono:** casual.
- **Texto:** como mucho una cinemática inicial y diálogos fijos.
- **Idiomas:** inglés y español.
- ⚠️ Sin vendedor con personalidad (Invest es un menú).

---

## 7. Mundo y niveles

### 7.1 Estructura ✅
Cada robo es un nivel formado por **salas cuadradas generadas proceduralmente y unidas con la semilla de la run**. Invest es un menú entre días. (Cambio aprobado por David el 2026-11-26; antes eran salas hechas a mano.)

### 7.2 Localizaciones ✅
**Banco, Museo y Casino.**
- ❓ P91: ¿Cómo se reparten por días (aleatorio, en orden, una por partida)? ¿Cada una tiene sus propias salas y tipos de botín?

### 7.3 Generación de niveles
- ✅ Salas cuadradas generadas proceduralmente + unión aleatoria con semilla. ❓ P87 (nº de salas, tamaño, conectores, entrada/salida, presupuesto de seguridad).
- ✅ El **tamaño del mapa crece** con los días (5.7).
- ⚠️ Implementación del prototipo (S12, S19, S20): salas de tamaño fijo con interior 5×5 colocadas en un tablero cuadrado; el mapa crece con el número de salas (14 en el día 1, +2 por día hasta 30) y el lado del tablero es ⌈√n⌉ (4×4 con 14–16 salas, 5×5 con 17–25, 6×6 con 26–30). Las salas quedan separadas al menos una casilla, con 1–4 pasillos de una celda alineados con sus centros.
- ⚠️ Implementación del prototipo (S22): el heist es por turnos. El jugador da hasta 3 pasos de sala por turno y Mayús termina el turno antes; después cada NPC da hasta 3 pasos. Durante el turno del jugador, E activa el prop interactivo más cercano de su sala (tragaperras o mesa de recarga); Mayús ya no interactúa con las tragaperras.
- ⚠️ Implementación del prototipo (S23–S25): el número de guardias, cámaras y detectores depende del día (S43); las mesas de recarga aparecen en una esquina inferior aleatoria de las salas (1 por cada 3 salas, nunca más de una por sala) y la cámara mantiene el zoom del mapa antiguo pero sigue al jugador con suavizado.
- ⚠️ Implementación del prototipo (S26): el HUD muestra `SCORE: <puntos>` con la fuente `Fonts/Micro5-Regular.ttf` y se actualiza con `bounty_changed`.
- ⚠️ Implementación del prototipo (S27): usar la mesa de recarga con E consume el turno entero del jugador (equivalente a gastar sus 3 pasos) y avisa a los NPC.
- ⚠️ Implementación del prototipo (S13, S15): las tragaperras se generan en filas de 2–4, pegadas al muro norte de 1–2 salas, y bloquean solo la celda de suelo que ocupa la máquina. Se descarta la fila si deja el mapa sin conexión.
- ⚠️ Implementación del prototipo (S16): todos los patrones de muro se dibujan en la capa base; las aberturas son de 1 celda en cualquier lado de la sala (sin el patrón 9 de puerta 3×3). El horizonte usa el color de fondo negro en vez de baldosas `blank`, para no pintar miles de celdas cada día.
- ⚠️ Implementación del prototipo (S17): las salas siguen la gramática de `map_preset.txt`: banda trasera de 4 filas (esquinas 7/6, laterales 5/4, tiras 1 y remates 3/2 junto a huecos) y borde frontal de 1 fila (esquinas 14/15, tramos 12 y remates 11/10 junto a huecos).
- ⚠️ Implementación del prototipo (S18, S19): los pasillos son rectos, de 1 celda de ancho, con muros laterales de 1 celda (5/4) y remates 16/17 y 10/11 en los bordes; cada sala recibe entre 1 y 4 pasillos alineados con el centro de la sala vecina. `map_preset.txt` se usa solo como referencia de estilo; la generación sigue siendo procedural.
- ⚠️ Implementación del prototipo (S20, S25): el jugador y los NPC se mueven de habitación en habitación (no de celda en celda) y aparecen en el centro de salas distintas; el mapa ya no cabe entero, así que una cámara con zoom fijo sigue al jugador con un suavizado ligero.
- ⚠️ Implementación del prototipo (S49, S50): revisado el ejemplo, el movimiento sigue sus guías (un tile negro por slot, que **no se pinta** en el juego). Cada WASD/paso avanza una guía, también entre slots de una misma sala grande; cada guía define un **tramo**, que es la unidad de movimiento, visión, ruido, vigilancia y captura; la sala completa solo se usa para los props y la salida.

---

## 8. Progresión y balance

- ✅ Progresión solo por dinero y objetos de Invest (sin mejoras permanentes ni venta). ⚠️ Sin habilidades ni experiencia (❓ P56 resuelta por P44; confírmalo).
- ✅ Dificultad por días: mapa más grande, más obstáculos, errores que penalizan más.
- ❓ P57 (accesibilidad), P58 (logros), P59 (rejugabilidad).
- Variables clave de balance: valor de cada error y su escalado por día, valor del botín, precio de objetos, escalada de guardias.

---

## 9. Interfaz y experiencia de usuario

### 9.1 Flujo de pantallas
```
Menú → Nueva partida / Continuar (✅ guardado en mitad de una run)
   → [Día N] Search → Heist → Invest (menú) → [Día N+1] … → Fin
```
❓ P35, P85

### 9.2 HUD y feedback
❓ P60 (errores acumulados, botín, equipo, turno, zonas de visión/ruido).

### 9.3 Menús, tutorial, accesibilidad
❓ P61, P62, P57

---

## 10. Arte y dirección visual ✅

- **Estilo:** pixel art 2D isométrico, **sprites de 16×16**.
- ✅ **Producción de arte:** hacen falta más texturas y crearlas o conseguirlas es parte del trabajo del equipo: tilesets y decorado propios para cada mapa (**Banco, Museo, Casino**), **guardias**, cámaras, láseres, objetos de botín, objetos de Invest, UI, etc. ❓ P96 (¿arte propio, packs de terceros o mezcla? Cualquier asset de terceros debe permitir el uso que se le vaya a dar).
- **Animaciones:** solo en **4 ejes** (4 direcciones).
- ❓ P92: tamaño de tile isométrico (con sprites de 16×16), paleta de colores y confirmar si "4 ejes" aplica también al movimiento; ❓ P65 (efectos visuales: ¿también limitados?).
- 💡 Representar conos de cámara y radios de guardias sobre la cuadrícula.
- 💡 En Godot: filtro `Nearest` y escalado entero para mantener el pixel art limpio.
- Tono casual → ⚠️ estética colorida y amigable (❓ P63 confirmar).

---

## 11. Audio y música
✅ Cada acción genera una pista de sonido. ❓ P66, P79

---

## 12. Diseño técnico

### 12.1 Plataforma
✅ PC. Requisitos mínimos ❓ P68.

### 12.2 Tecnología
✅ Godot 4.7.2, GDScript. Control de versiones y build ❓ P67 (💡 Git).

### 12.3 Arquitectura (💡 propuesta)
- **Flujo:** autoload `GameManager` (día, fase, dinero, semilla) con escenas `Search`, `Heist` e `Invest` (menú).
- **Mapa:** `TileMapLayer` isométrico con orden por Y.
- **Turnos:** `TurnManager` con cola de actores; pathfinding con `AStarGrid2D`.
- **Visión:** cálculo por casillas (cono de cámaras, radio de guardias) con bloqueo por muros.
- **Ruido:** bus de eventos `NoiseEvent` (si se confirma ❓ P79).
- **Registro de errores:** recurso `RunLog` que se rellena en el Heist (evaluación ❓ P95).
- **Generación:** salas como `PackedScene` con marcadores de conexión, ensambladas con semilla.
- **Datos:** objetos, errores, Invest y localizaciones como `Resource` (`.tres`).
- **Localización:** textos en tablas de traducción (EN/ES) con `TranslationServer`.

### 12.4 Guardado ✅
- La partida **se puede guardar en mitad de una run**.
- ❓ P93: ¿también en mitad del Heist o solo entre fases/días? ¿Se puede recargar tras perder (permite repetir un fallo) o el guardado se consume al cargarlo?
- 💡 Guardar el estado de la run + la semilla del nivel facilita guardar incluso a mitad de turno.
- ⚠️ Prototipo (S11): además del guardado de partida pendiente, el menú provisional guarda el **mayor dinero alcanzado** en `user://high_score.cfg` y lo muestra en MENU. Es solo el récord, no una partida guardada.

### 12.5 Rendimiento, telemetría
❓ P68, P70

---

## 13. Monetización
❓ P71

---

## 14. Producción y planificación

### 14.1 Equipo ✅
Hugo, Daniel, Sam, Samuel, Álvaro y David. ❓ P94 (reparto de roles).

### 14.2 Hitos, presupuesto, QA
❓ P7, P72, P73
💡 **Prototipo mínimo:** una sala, turnos en cuadrícula, un guardia con visión, robar un objeto, salir y mostrar un resultado simple.

### 14.3 Alcance
Para 6 personas, ✅ el contenido acotado (3 localizaciones, 4 direcciones, sprites 16×16, narrativa mínima, Invest como menú) es manejable. El mayor coste será el **sistema de turnos/visión/IA**, la **generación de salas** y la **producción de arte** (tres mapas distintos, guardias, etc.).

---

## 15. Riesgos

| Riesgo | Prob. | Impacto | Mitigación |
|---|---|---|---|
| Search aburrido si todo es visible y sin límite | Media | Alto | Definir qué aporta (❓ P86) |
| Resultado del robo poco claro sin fase de veredicto | Media | Alto | Mostrar cada error con su causa (❓ P35, P95) |
| Escalada por turnos mal calibrada | Media | Alto | Prototipo y pruebas tempranas (❓ P81) |
| Salas aleatorias que generen niveles imposibles o triviales | Alta | Alto | Presupuesto de seguridad y validación (❓ P87) |
| Perder todo al fallar frustra, sin mejoras permanentes | Media | Medio | Valorar meta-progresión (❓ P13) |
| Guardar a mitad de run permite repetir fallos (save scumming) | Media | Medio | Definir política de guardado (❓ P93) |
| Poca variedad con solo 3 localizaciones | Media | Medio | Variar salas y objetos (❓ P91) |

---

## 16. Anexos

### 16.1 Glosario
| Término | Definición |
|---|---|
| **Search** | Fase de inspección y planificación |
| **Heist** | Fase de ejecución por turnos |
| **Invest** | Fase de compra de objetos con el dinero robado (menú) |
| **Run** | Partida completa de 5–9 días |

### 16.2 Estado de las preguntas
- **Resueltas ✅:** P1 (equipo), P2, P3, P14, P15, P19–P23, P24–P34, P36, P38 (parcial), P40–P45, P47–P55, P63, P64, P67.
- **Críticas pendientes:** P95, P82, P83, P77, P78, P74, P75, P76, P85, P86, P87, P89.
- **Pendientes:** P4–P13, P16–P18, P35, P37, P38, P39, P56–P62, P65, P66, P68–P73, P79–P81, P84, P88, P90–P94, P96.

### 16.3 Supuestos de diseño de la IA (sin confirmar)
Decisiones que una IA ha tenido que **suponer** para poder avanzar en el código y que **nadie del equipo ha confirmado**. Cualquier IA que asuma algo no definido en este GDD debe añadirlo aquí (no decidirlo en silencio). Cuando el equipo lo valide, se mueve a su sección con ✅ y se borra de esta tabla.

| ID | Supuesto | Relacionado | Dónde se aplica | Autor / fecha |
|---|---|---|---|---|
| S1 | El número de días de la run se sortea al empezar, entre 5 y 9 | P85 | `RunManager.start_run()` | IA de Daniel · 2026-11-26 |
| S2 | Mientras no exista umbral, todo robo del que se escapa cuenta como éxito | P82, P83 | `RunLog.is_success()` | IA de Daniel · 2026-11-26 |
| S3 | El dinero del botín se suma al escapar del Heist, y solo si el robo es un éxito | 5.5, P83, P95 | `RunManager.advance()` | IA de Daniel · 2026-11-26 |
| S4 | La captura termina la run en el acto (pantalla de Game Over), sin pasar por Invest | P78 | `RunManager.fail_run()` | IA de Daniel · 2026-11-26 |
| S5 | Al acabar el último día se pasa a una pantalla de fin de run; luego, vuelta al menú | P85 | `RunManager.advance()` | IA de Daniel · 2026-11-26 |
| S6 | Cada error se registra con un identificador y un peso numérico; el escalado por día aún no se aplica | 5.1.3, 5.7 | `RunLog.add_error()` | IA de Daniel · 2026-11-26 |
| S7 | La partida se puede reproducir con una semilla (misma semilla = misma run) | 12.3, P93 | `RunManager.run_seed` | IA de Daniel · 2026-11-26 |
| S8 | El casino se genera 100% proceduralmente con salas cuadradas conectadas por corredores, en lugar de salas hechas a mano | 7.1, 7.3, P87 | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd` | IA de David · 2026-11-26 |
| S9 | Ser visto por un NPC registra un error en `RunLog` con peso según la cercanía (ver S41), en vez de terminar la run en el acto | P77, P78, P95 | `Scenes/npcs/stalker.gd`, `Scripts/core/run_log.gd` | IA de David · 2026-11-26 |
| S10 | **Sustituido por S41** (2026-12-21). Antes: peso por distancia en celdas | P77 | `Scenes/npcs/stalker.gd` | IA de David · 2026-11-26 |
| S11 | El récord persistente es el mayor dinero alcanzado en una run (y el día en que se alcanzó); se guarda en `user://high_score.cfg` y se muestra solo en el menú provisional | 5.5, 12.4, P85, P93 | `Scripts/singleton/high_score.gd`, `Scripts/phases/phase_placeholder.gd` | IA de David · 2026-12-02 |
| S12 | El mapa crece solo con el número de salas: 14 en el día 1 y +2 por día hasta 30; el tablero es ⌈√n⌉×⌈√n⌉ y su tamaño en celdas se deriva de él (47×47 con 14–16 salas, 58×58 con 17–25, 69×69 con 26–30); la semilla del día mezcla `run_seed` con el número de día | 5.7, 7.3, P87 | `Scripts/singleton/game_manager.gd`, `Scripts/singleton/casino_grid.gd` | IA de David · 2026-12-02, revisado 2026-12-11 |
| S13 | Las tragaperras se colocan en filas de 2-4 contra el muro norte de 1-2 salas deterministas (fuera de entrada/salida y si no rompen la conectividad); la regla inicial de bloquear 3 filas queda sustituida por S15 | 7.1, 7.3, P87 | `Scripts/singleton/game_manager.gd` | IA de David · 2026-12-02 |
| S14 | En el prototipo cada NPC avanza hasta 3 habitaciones por turno (2 si investiga o persigue, S47) (paso animado de 0.27 s) siguiendo el grafo de salas, igual que el jugador | 5.8, 7.3 | `Scenes/npcs/stalker.gd` | IA de David · 2026-12-04, revisado 2026-12-11 |
| S15 | La tragaperras ocupa 1×2 (fila de muro + primera fila de suelo); su sprite se dibuja hacia arriba y solo bloquea la celda de suelo central | 7.1, 7.3, P87 | `Scripts/singleton/game_manager.gd`, `Scenes/prefabs/animated/slot_machine.tscn` | IA de David · 2026-12-03 |
| S16 | Los patrones de muro pertenecen a la capa base, las aberturas son de 1 celda en cualquier lado de la sala (se retira la puerta sur de 3×3, patrón 9) y el horizonte es negro liso (color de fondo, sin baldosas) | 7.2, 7.3, P91 | `Scripts/singleton/terrain_generator.gd` | IA de David · 2026-12-03, revisado 2026-12-10 |
| S17 | Las salas copian la gramática del preset: banda trasera de 4 filas (esquinas 7/6, laterales 5/4, tiras 1, remates 3/2 junto a huecos) y borde frontal de 1 fila (esquinas 14/15, tramos 12, remates 11/10 junto a huecos) | 7.3, P87 | `Scripts/singleton/terrain_generator.gd`, `Scenes/scenario/casino.tscn` | IA de David · 2026-12-09 |
| S18 | Los pasillos son rectos, de 1 celda de ancho, y se dibujan con muros de 1 celda que usan la misma gramática que las salas (5/4 en los laterales, 16/17 arriba y 10/11 abajo); `map_preset.txt` es solo una referencia de estilo y la generación sigue siendo procedural | 7.1, 7.3, P87, P92 | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd` | IA de David · 2026-12-09, revisado 2026-12-10 |
| S19 | Las salas tienen un interior fijo de 5×5 y se colocan en un tablero cuadrado de huecos separados por al menos una casilla; cada hueco mide 11×11 celdas (sala de 7 de ancho × 10 de alto, con banda trasera de 4 filas) y cada sala recibe entre 1 y 4 pasillos de 1 celda (como máximo uno por lado) | 7.1, 7.3, P87 | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd` | IA de David · 2026-12-09, revisado 2026-12-10 |
| S20 | El jugador y los NPC se mueven entre habitaciones contiguas y aparecen en el centro de salas distintas; el mapa ya no cabe entero, así que una cámara con zoom fijo sigue al jugador con un suavizado ligero | 5.8, 7.3, P87 | `Scripts/player.gd`, `Scenes/npcs/stalker.gd`, `Scripts/singleton/game_manager.gd`, `Scenes/main.tscn` | IA de David · 2026-12-10, revisado 2026-12-11 |
| S21 | Con el movimiento por habitaciones, los props interactivos se colocan en celdas de sala y se activan cuando el jugador comparte su sala; E actúa sobre la mesa de recarga y las tragaperras de la sala, y Mayús deja de interactuar para terminar el turno | 7.3, P87, P91 | `Scripts/singleton/game_manager.gd`, `Scripts/interactive/` | IA de David · 2026-12-10, revisado 2026-12-11 |
| S22 | El heist es por turnos: el jugador da como máximo 3 pasos de sala y Mayús termina el turno antes; si gasta los 3 pasos el turno acaba solo. Después cada NPC da hasta 3 pasos, en orden, y vuelve el turno del jugador | 5.1.2, 5.8, 7.3, P74, P75 | `Scripts/player.gd`, `Scripts/singleton/game_manager.gd`, `Scenes/npcs/stalker.gd` | IA de David · 2026-12-11 |
| S23 | El número de NPC lo fija la tabla por días de S43 (antes ~1 por cada 5 salas); cada uno aparece en una sala distinta, a 2 pasos de sala o más de la entrada | 5.8, 7.3, P77 | `Scripts/singleton/game_manager.gd` | IA de David · 2026-12-11 |
| S24 | Las mesas de recarga se generan como las tragaperras (posiciones aleatorias por semilla) pero en una esquina inferior de la sala, sobre una celda de suelo libre y sin romper la conectividad; hay 1 por cada 3 salas (mínimo 2) | 7.3, P87 | `Scripts/singleton/game_manager.gd` | IA de David · 2026-12-11 |
| S25 | La cámara mantiene el zoom del encuadre de mapa antiguo (~36 celdas de alto) y sigue suavemente al jugador en lugar de encuadrar el mapa completo, que ya no cabe | 5.8, 7.3, P92 | `Scripts/singleton/game_manager.gd`, `Scenes/main.tscn` | IA de David · 2026-12-11 |
| S26 | El HUD del prototipo muestra `SCORE: $<puntos>` en la esquina superior izquierda con la fuente `Fonts/Micro5-Regular.ttf`, usando `bounty` como puntuación y actualizándose con la señal `bounty_changed` | 5.5, 12.4, P85 | `Scripts/ui/hud.gd`, `Scenes/ui/hud.tscn`, `Scenes/main.tscn`, `Scripts/singleton/game_manager.gd` | IA de David · 2026-12-11 |
| S27 | En el prototipo ya no se generan mesas de recarga (`refill_table`, escena conservada). Usar una tragaperras con E durante el turno del jugador consume 1 movimiento (como un paso de sala) y avisa a los NPC; si era el último movimiento, termina el turno. E activa solo el prop interactivo más cercano de la sala | 7.3, P87, P91 | `Scripts/interactive/slot_machine.gd`, `Scripts/player.gd`, `Scripts/singleton/game_manager.gd` | IA de David · 2026-12-11 (actualizado 2026-12-18) |
| S28 | Captura: un NPC que **ya te perseguía** te captura si termina un paso en tu sala o empieza su turno en ella, y la run termina (S4). Un NPC que te ve por primera vez solo pasa a perseguirte, así que siempre tienes al menos un turno para huir (salvo que te vea con tu último paso) | P77, P78 | `Scenes/npcs/stalker.gd` (`_is_capturing()`, `_capture()`), `Scripts/singleton/game_manager.gd` (`_on_player_captured()`) | IA de Daniel · 2026-12-15 |
| S29 | La visión de los NPC se comprueba tras cada paso del jugador y de cada NPC, no solo al empezar el turno del NPC; entrar en la sala de un NPC te delata en el acto | P76, P77 | `Scenes/npcs/stalker.gd` (`check_player()`), `Scripts/player.gd`, `Scripts/singleton/game_manager.gd` (`notify_player_moved()`) | IA de Daniel · 2026-12-15 |
| S30 | Si un NPC que te perseguía te pierde de vista, investiga la sala a la que te vio ir y después vuelve a patrullar | P77 | `Scenes/npcs/stalker.gd` (`check_player()`) | IA de Daniel · 2026-12-15 |
| S31 | Pistas visuales provisionales de seguridad (formas y texto, sin arte): icono sobre cada guardia (– patrulla, ? investiga, ! persigue), su sala teñida con el color del estado (= zona que vigila), anillo en el guardia que se mueve y verde bajo el jugador, aviso "SPOTTED! +peso" con destello rojo, pausa de 1,5 s con "CAUGHT!" antes del Game Over, indicador de turno, contador de errores y flechas en el borde hacia guardias fuera de cámara. Textos en inglés con `tr()` | 9.2, 10, P60 | `Scripts/security/security_overlay.gd`, `Scenes/security/security_overlay.tscn`, `Scripts/singleton/game_manager.gd` | IA de Daniel · 2026-12-15 |
| S32 | Tienda "mercado negro" del prototipo: se abre con F1 **cada 3 días** (antes del día 4, 7, 10…). Usa `GameManager.bounty` como dinero del nivel (`SCORE: $n` en HUD, se reinicia cada día) y `GameManager.total_bounty` como dinero acumulado de toda la racha/run (`BOUNTY: $n` en la tienda, lo que se gasta al comprar; se reinicia al empezar el día 1). Muestra `BOUNTY` debajo de los objetos junto a Close (reducido un 10%), y `$precio` encima de cada botón; cubre el fondo con gris muy oscuro al 50 % de alpha y oculta el resto de la interfaz mientras se compra. Ofrece 3 cartas aleatorias de un pool de 3 perks (precios x10: 1200/1600/2000). La habilidad comprada se elimina del pool de esa visita y solo afecta al día siguiente: `movimiento_extra` (+1 paso), `que_suertudo` (triplica la probabilidad de ganar en tragaperras) y `paso_silencioso` (los guardias solo ven su propia sala, S41). Integración con la fase INVEST real pendiente de unificar contadores (P85/P87) | 5.6, 5.8, 7.3, 12.4, P85, P87 | `Scripts/shop/habilidad_data.gd`, `Resources/skills/*.tres`, `Scripts/ui/carta_habilidad.gd`, `Scenes/ui/carta_habilidad.tscn`, `Scripts/ui/tienda_ui.gd`, `Scenes/ui/tienda_ui.tscn`, `Scripts/singleton/game_manager.gd`, `Scripts/interactive/slot_machine.gd`, `Scenes/npcs/stalker.gd` | IA de David · 2026-12-17 (actualizado 2026-12-18) |
| S33 | La fase Search arranca al inicio de cada día sobre el mapa ya generado en `main.tscn` (tanto con F6/F1 como desde `RunManager` con F5) con cámara libre (paneo WASD/arrastre, zoom con rueda, `[F]` y `[C]`) y música `SongSearch.wav` en bucle; al iniciar el Heist pasa sobre el mismo mapa sin regenerarlo y reproduce `SongCasino.mp3` en bucle | 4.1, 4.7, 5.1.1, 11, P18, P66, P86 | `Scenes/phases/search_phase.tscn`, `Scripts/phases/search_phase.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/core/run_manager.gd` | IA de Samuel · 2026-12-20 |
| S34 | El trazado de rutas en Search encadena salas conectadas con clic izquierdo (deshacer con clic derecho/Z/Backspace, limpiar con X), calcula pasos y turnos estimados (teniendo en cuenta `movimiento_extra`) y marca en amarillo los finales de turno. La ruta persiste durante el Heist como guía visual tenue opcional (`[R]`) | 5.1.1, P86 | `Scripts/phases/search_phase.gd` | IA de Samuel · 2026-12-20 |
| S35 | En Search se muestran sobre el mapa entrada (`START`), salida (`EXIT`), número de tragaperras, radio de patrulla (BFS de 2 salas) y alcance de visión del guardia con línea de visión (al pasar/hacer clic en su sala o con `[P]`), sin panel flotante de texto para dejar despejada la esquina inferior derecha | 5.1.1, 5.2, P75, P86 | `Scripts/phases/search_phase.gd` | IA de Samuel · 2026-12-20 |
| S36 | Durante el turno del jugador en el Heist, pulsar `E` dentro de la sala `EXIT` permite escapar del nivel, sincroniza el botín (`GameManager.bounty`) en `RunManager.run_log.stolen_value` y abre `HeistResult` con el veredicto, botín asegurado y desglose de errores/pesos antes de avanzar a `Invest` (`RunManager.advance()` en F5) o al siguiente día / tienda cada 3 días (en F6), conservando `F1` como atajo de depuración | 4.4, 5.1.2, 5.1.3, P35, P84, P95 | `Scenes/ui/heist_result.tscn`, `Scripts/ui/heist_result.gd`, `Scripts/singleton/game_manager.gd` | IA de Samuel · 2026-12-20 |
| S37 | El HUD real del Heist (`Scenes/ui/hud.tscn`, grupo `heist_hud`) sustituye los textos provisionales de turno y errores de `SecurityOverlay`, incluye un botón clicable `PASAR TURNO [SHIFT]` (esquina inferior derecha), y muestra: botín del nivel y total de la run, errores y peso acumulado, día/ronda/turno con puntos de movimiento visuales y aviso contextual, huecos de perks/objetos equipados, pausa `[ESC]` y capas tácticas conmutables de Visión `[V]`, Ruido `[N]` y Ruta `[R]` | 5.1.2, 5.3, 5.4, 9.2, P60, P79 | `Scenes/ui/hud.tscn`, `Scripts/ui/hud.gd`, `Scripts/ui/heist_tactical_layers.gd`, `Scripts/security/security_overlay.gd` | IA de Samuel · 2026-12-20 |
| S38 | Menú Principal (`main_menu.tscn`, F5) con tipografías pixel legibles (`Pixelify Sans` + `Jersey 10`), título `SHIFT` ampliado, música `SongMainMenu.mp3`, récord `HighScore`, semilla opcional y botones biselados con iconos; Opciones (`user://settings.cfg`); Pausa `[ESC]`; pantallas `Game Over` y `Run End`; y maqueta visual interactiva de la fase `Invest` (`invest_phase.tscn`, `SongShop.mp3`, compra de perks del día siguiente con `RunManager.spend()` y vista previa de 3 huecos de equipo) | 4.4, 5.4, 5.6, 9.1, 9.3, 12.4, P61, P85, P88, P90 | `Scripts/ui/ui_settings.gd`, `Scenes/phases/main_menu.tscn`, `Scenes/phases/invest_phase.tscn`, `Scenes/phases/game_over.tscn`, `Scenes/phases/run_end.tscn`, `Scenes/ui/options_menu.tscn`, `Scenes/ui/pause_menu.tscn`, `Scripts/core/run_manager.gd`, `project.godot` | IA de Samuel · 2026-12-20 |
| S39 | Localización completa ES/EN mediante tabla `Localization/translations.csv` y `TranslationServer`: en el primer arranque autodetecta el idioma del sistema (`es` o `en`) y permite cambiarlo en caliente desde el Menú Principal y Opciones | 1.3, 6, 12.3 | `Localization/translations.csv`, `Scripts/ui/ui_settings.gd`, `project.godot` | IA de Samuel · 2026-12-20 |
| S41 | Visión por salas: el guardia ve su sala (error `spotted_close`, peso 1.0, y persigue) y las salas contiguas conectadas (`spotted_far`, peso 0.4, y solo investiga, salvo que ya persiguiera). Así nunca descubre y captura en el mismo turno. Patrullando solo ve la contigua hacia la que mira; alertado, todas. Cada tipo de avistamiento se registra una vez por encuentro, hasta que el guardia vuelve a patrullar sin ver al jugador. "Paso silencioso" anula la visión a las contiguas. Search y la capa `[V]` usan la misma función | P76, P77, P95 | `Scenes/npcs/stalker.gd` (`get_watched_zones()`, `check_player()`), `Scripts/phases/search_phase.gd`, `Scripts/ui/heist_tactical_layers.gd` | IA de Daniel · 2026-12-21 |
| S42 | El ruido y los avisos de los dispositivos solo alertan a guardias a 2 pasos de sala o menos | P79 | `Scenes/npcs/stalker.gd` (`hear_alert()`) | IA de Daniel · 2026-12-21 |
| S43 | Seguridad por día (guardias/cámaras/detectores): día 1: 0/0/0; 2: 1/0/0; 3: 1/1/0; 4: 2/2/1; 5: 2/2/2; 6–7: 3/3/3; 8–9: 4/4/4. El día 1 empieza sin amenazas y sirve para aprender (los refuerzos de S46 sí llegan) | 5.7, P81, P87 | `Scripts/security/security_schedule.gd`, `Scripts/singleton/game_manager.gd` | IA de Daniel · 2026-12-21 |
| S44 | Cámara: vigila siempre su sala (entera, S51) y un tramo contiguo que cambia cada ronda en orden fijo (nunca la entrada ni la salida). Al ver al jugador registra `spotted_camera` (0.4, una vez hasta que sale de su vista) y avisa a los guardias cercanos; no captura. No aparece en la entrada ni en la salida y siempre queda un camino que evita las salas con cámara | P38, P75, P76 | `Scripts/security/security_camera.gd`, `Scripts/singleton/game_manager.gd` | IA de Daniel · 2026-12-21 |
| S45 | Detector de movimiento: cubre su sala y se enciende en rondas alternas. Cada entrada o salida del jugador con él encendido registra `motion_detected` (0.2) y avisa a los guardias cercanos; no captura. Cámaras y detectores muestran su estado actual y el de la ronda siguiente en Search y en el Heist, con formas provisionales | P38, P60, P75 | `Scripts/security/motion_detector.gd`, `Scripts/security/security_overlay.gd` | IA de Daniel · 2026-12-21 |
| S46 | Refuerzos: en la ronda 8 y después cada 4 rondas entra un guardia por la entrada, también el día 1, y va a investigar la sala donde está el jugador en ese momento. Se avisa en pantalla desde 2 rondas antes. Sin límite de refuerzos | 5.1.2, P81 | `Scripts/security/security_schedule.gd`, `Scripts/singleton/game_manager.gd` (`_spawn_reinforcement_if_due()`), `Scripts/security/security_overlay.gd` | IA de Daniel · 2026-12-21 |
| S47 | Un guardia que investiga o persigue da como máximo 2 pasos por turno, uno menos que el jugador, para que huir sea posible | P74, P77 | `Scenes/npcs/stalker.gd` (`alert_steps_per_turn`) | IA de Daniel · 2026-12-21 |
| S48 | Al completar un robo victorioso (`escape_heist()` y pantalla `RUN_END`) suena `Sounds/Effects/SoundWin.mp3` por el bus `SFX`; al ser capturado (`_on_player_captured()` / `GAME_OVER`) suena `Sounds/Effects/SoundLose.mp3` desde el momento de la captura sin cortarse al pasar a `Game Over`, y ambos se detienen al cambiar a otra fase con música | 11, P66 | `Scripts/singleton/game_manager.gd` (`_outcome_sfx`, `escape_heist()`, `_on_player_captured()`, `_on_run_phase_changed()`) | IA de Álvaro · 2026-12-21 |
| S40 | Generación procedural del tablero inspirada en el ejemplo manual de `Scenes/scenario/casino.tscn`: además de salas 5x5, se fusionan slots adyacentes para crear salas grandes (2x1, 1x2, 3x1, 1x3) con pasillos de 1 celda en los lados compartidos; los pasillos se dibujan con la gramática de muros del ejemplo (tira superior/caps). Tamaño de tablero +10% (presupuesto de salas por día: base 14 día 1 ×1,1, tope 33) para partidas algo más grandes. Distribución/forma exacta pendiente de ajuste de diseño | 5.1.1, 7.1, 7.3, P86, P94 | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd`, `Scripts/singleton/game_manager.gd`, `Scenes/scenario/casino.tscn` (ejemplo) | IA de David · 2026-12-21 |
| S49 | Revisado el ejemplo: los tiles negros en el centro de cada sala de 5x5 delimitan por dónde se mueve el jugador. El tablero usa una **guía por slot** (centro de su interior 5x5), también dentro de las salas grandes de S40; jugador y NPC avanzan una guía por WASD/paso, con enlaces entre slots de la misma sala y entre salas unidas por pasillo. La interacción con props y la salida siguen calculándose por la sala que contiene la guía; visión y captura pasan a tramos (S50). Las guías son solo lógicas: **no se pintan** en el juego. Dirección confirmada por David el 2026-12-21 | 5.1.2, 5.8, 7.3, P74, P77, P86 | `Scripts/singleton/casino_grid.gd`, `Scripts/player.gd`, `Scenes/npcs/stalker.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/singleton/terrain_generator.gd` | IA de David · 2026-12-21 |
| S50 | La unidad de las reglas es el **tramo**: la parte de una sala alrededor de una guía (S49). Una sala 1x1 tiene un tramo y una fusionada, uno por slot. Donde S28–S30 y S41–S47 dicen "sala" se aplica el tramo: visión, oído, patrulla, captura (hay que alcanzar el tramo del jugador), detectores y rutas de Search (las cámaras son la excepción, S51), cuyos turnos coinciden así con los pasos reales. Los dispositivos no aparecen en ningún tramo de las salas de entrada o salida | 5.1.1, 5.8, P74, P76, P77, P86 | `Scripts/singleton/casino_grid.gd` (`zone_*`), `Scenes/npcs/stalker.gd`, `Scripts/security/`, `Scripts/singleton/game_manager.gd`, `Scripts/phases/search_phase.gd`, `Scripts/ui/heist_tactical_layers.gd` | IA de Daniel · 2026-12-21 |
| S51 | Las cámaras vigilan **toda** su sala, aunque esté fusionada, más un tramo contiguo que cambia cada ronda. Como máximo una cámara por sala y ningún detector en una sala con cámara. Así las salas grandes añaden dificultad. Confirmado por Daniel | P38, P75, P76 | `Scripts/security/security_camera.gd`, `Scripts/singleton/game_manager.gd` (`_spawn_security_devices()`) | IA de Daniel · 2026-12-21 |
| S52 | En una sala grande (2 tramos o más), la cámara vuelve a detectar al jugador al empezar cada ronda que siga dentro: otro `spotted_camera` (0.4) y otro aviso a los guardias cercanos. En salas 1x1 cuenta una sola vez hasta salir de su vista. Confirmado por Daniel | P38, P76, P95 | `Scripts/security/security_camera.gd` (`_on_round_started()`) | IA de Daniel · 2026-12-21 |
| S53 | Las cámaras muestran el sprite `Textures/Security/cameraSprite.png` en la esquina superior derecha del muro y los detectores de movimiento pasan a colocarse como arcos `Textures/Security/metal_detector_arch.png` en puertas que conectan dos salas distintas (alternando encendido/apagado cada ronda y disparándose solo al atravesar esa puerta activa). Al detectar al jugador, tanto cámaras como arcos reproducen el primer segundo (`1.0 s`) de `Sounds/Effects/SoundCameraAlert.mp3` | 10, 11, P38, P66, P75 | `Scenes/security/security_camera.tscn`, `Scripts/security/security_camera.gd`, `Scenes/security/motion_detector.tscn`, `Scripts/security/motion_detector.gd`, `Scripts/security/security_overlay.gd`, `Scripts/singleton/game_manager.gd` | IA de Álvaro · 2026-12-21 |
| S54 | Salas con jarrones rompibles (`Textures/Breakable/breakable pots (white).png`): aparecen solo en días superiores al día 4 (`day > 4`), entre 0 y 2 salas por nivel (`randi_range(0, 2)`). Al entrar por primera vez en una de estas salas, los jarrones pasan a su estado destruido en el suelo, suena solo el primer segundo (`1.0 s`) de `Sounds/Effects/SoundPlayerNoise3.mp3`, se registra el error `pot_broken` (peso 0.2) y se alerta a los guardias cercanos igual que un detector | 5.1.2, 5.3, 10, 11, P38, P66, P79, P80 | `Scenes/security/breakable_pot_room.tscn`, `Scripts/security/breakable_pot_room.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/ui/heist_tactical_layers.gd`, `Scripts/ui/heist_result.gd` | IA de Álvaro · 2026-12-21 |
| S55 | Decoración visual de salas de casino: ~65 % de las salas libres (excluyendo entrada, salida, salas con tragaperras, tesoros, caja fuerte y salas con jarrones) se decoran **únicamente** con `blackjack_table.png`, `jackpot_wheel.png`, `lucky_dice_sculpture.png` y `roulette_table.png`, colocados estrictamente en las **esquinas exteriores y bordes laterales** de la sala (nunca en el centro ni cerca de puertas) | 7.2, 7.3, 10, P87, P91 | `Scenes/prefabs/casino_decor.tscn`, `Scripts/interactive/casino_decor.gd`, `Scripts/singleton/game_manager.gd` (`_spawn_casino_decorations()`) | IA de Álvaro · 2026-12-21 |
| S56 | Tesoros menores (`Textures/Treasure/gold_bullion_pallet.png`): se generan en cantidad aleatoria acotada que crece con los días (`1–2` días 1–2, `2–3` días 3–4, `2–4` días 5–6, `3–5` días 7+), con probabilidad moderada de atraer vigilancia cercana sin acumular protección excesiva. Pulsar `E` en su sala gasta 1 paso, otorga una recompensa aleatoria creciente por día (`$180–$320` en día 1 + `$75–$120` por día), reproduce `Sounds/Effects/SoundCoins.wav` y elimina el sprite | 4.3, 5.1.2, 5.5, 5.7, 10, 11, P66, P87, P91 | `Scenes/prefabs/minor_treasure.tscn`, `Scripts/interactive/minor_treasure.gd`, `Scripts/singleton/game_manager.gd` | IA de Álvaro · 2026-12-21 |
| S57 | Tesoro principal — Caja fuerte (`SafeClose.png` → `SafeOpen.png`): aparece exactamente **1 por robo**, siempre en una **sala pequeña (`1x1`) apartada en esquina/borde exterior del mapa** (fuera de los cruces centrales y colocada en una esquina de la sala), con protección aleatoria progresiva pero justa (día 1 sin protección; días siguientes combinan guardia cercano a 1–2 pasos, arco en puerta o cámara en sala contigua sin bloquear). En su sala ofrece un recuadro con 2 opciones: `[E]` abrir en silencio gastando **2 turnos completos** (`SoundGetCoin2.mp3`), o `[F]`/botón abrir al instante haciendo ruido (`SoundPlayerNoise.mp3`) y alertando a los guardias | 4.3, 5.1.2, 5.3, 5.5, 5.7, 10, 11, P66, P74, P79, P87, P91 | `Scenes/prefabs/safe_treasure.tscn`, `Scripts/interactive/safe_treasure.gd`, `Scripts/singleton/game_manager.gd` | IA de Álvaro · 2026-12-21 |
| S58 | Catálogo de tienda completado con **10 objetos tácticos activos** (`ShopCatalog`: Inhibidor de Cámara, Abrecajas Silencioso, Cortacircuitos, Dardo Sedante con recorte del dardo solo de `icon_dardo.png`, Señuelo Sonoro con icono propio `Textures/Icons/icon_senuelo.png`, Bomba de Humo `icon_bomb.png`, Adrenalina `icon_adrenalina.png`, Pulso EMP con icono propio `Textures/Icons/icon_emp.png`, Imán de Botín `icon_magnet.png` y Borrador de Huellas `icon_brush.png`), sorteados de 3 en 3 en `InvestPhase` (F5) y `TiendaUI` (F6/F1), equipables en hasta 3 huecos y utilizables durante el turno del jugador haciendo clic en el HUD o pulsando `[1]`–`[3]` | 5.4, 5.5, 5.6, 9.2, P39, P60, P88, P90 | `Scripts/shop/shop_catalog.gd`, `Textures/Icons/icon_senuelo.png`, `Textures/Icons/icon_emp.png`, `Scripts/singleton/game_manager.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/ui/tienda_ui.gd`, `Scripts/ui/carta_habilidad.gd`, `Scripts/ui/hud.gd` | IA de Álvaro · 2026-12-21 (iconos `icon_senuelo.png` e `icon_emp.png` actualizados por IA de Samuel) |
| S59 | Al escapar con éxito del **último día** de una run (`day >= total_days`), `RunManager.advance()` no abre la tienda (`Phase.INVEST`), sino que pasa directamente de `Phase.HEIST` (`HeistResult`, cuyo botón muestra `TERMINAR RACHA`) a `Phase.RUN_END`, contabilizando como botín final el dinero restante de `RunManager.money` tras compras previas. Confirmado por Samuel | 4.1, 4.4, 5.4, 5.5, 9.1, P85 | `Scripts/core/run_manager.gd`, `Scripts/ui/heist_result.gd`, `Scripts/phases/run_end.gd` | IA de Samuel · 2026-12-21 |
| S60 | Rebalanceo general y pulido profesional de UI: nuevo icono `Textures/Icons/icon_emp.png` para `pulso_emp`; barra de inteligencia del próximo golpe en `InvestPhase`; botín de caja fuerte (`$500–$650` + `$125–$165/día`) y precios de tienda ajustados (`$400–$1050`); récord y día separados en el menú principal + píldora inferior clara `PULSA INTRO PARA EMPEZAR`; nube animada de humo/niebla y neblina en bordes al activar `bomba_humo`; borde dinámico por turno en el HUD; y pulido visual unificado con hover SFX en `MainMenu`, `InvestPhase`, `GameOver` (saldo neto), `RunEnd`, `PauseMenu`, `OptionsMenu` y `HeistResult` (tipografía y escala actualizadas en S61) | 4.4, 5.4, 5.5, 5.7, 7.3, 9.1, 9.2, 9.3, P61, P81, P87, P88 | `Scripts/security/security_overlay.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/shop/shop_catalog.gd`, `Textures/Icons/icon_emp.png`, `Scripts/ui/ui_settings.gd`, `Scripts/ui/hud.gd`, `Scripts/ui/pause_menu.gd`, `Scripts/ui/options_menu.gd`, `Scripts/ui/heist_result.gd`, `Scripts/phases/main_menu.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/phases/game_over.gd`, `Scripts/phases/run_end.gd`, `Localization/translations.csv` | IA de Samuel · 2026-12-21 |
| S61 | Título completo centrado **`SHIFT ROBBERY METHOD`** en el menú principal (sin eslogan extra ni iconos); tipografía UI pixel altamente legible **`Jersey 25`** (SIL OFL 1.1, compañera de `Jersey 10`) con escala óptica `1.18×` en UI y overlays; tragaperras bloqueadas los días 1–2 (`SLOT_MACHINE_MIN_DAY = 3`) y probabilidad reducida al **6–10 %** (tope `25 %` con `que_suertudo`); generación de pasillos corregida con `_adjacent_slot_contact()` (incluye salas fusionadas), pasada anti-callejones sin salida y 60 % de bucles adicionales para flanquear guardias; escalado ampliado a `14..36` huecos (`+3/día`), seguridad `1/0/0 → 5/4/4`, refuerzos en rondas `10/11/12` y salas de jarrones desde el día 3 (`1..4`) | 4.4, 5.1.2, 5.7, 7.1, 7.3, 9.1, 9.2, P61, P81, P87, P91 | `Fonts/Jersey25/`, `Scripts/ui/ui_settings.gd`, `Scripts/phases/main_menu.gd`, `Scripts/phases/search_phase.gd`, `Scripts/security/security_overlay.gd`, `Scripts/security/security_schedule.gd`, `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/interactive/slot_machine.gd`, `Localization/translations.csv` | IA de Samuel · 2026-12-21 |
| S62 | Economía inicial ajustada para evitar exceso de oro al principio (Día 1: **1** lingote `$90–$140` + caja fuerte `$300–$400`; escala hasta `4–5` lingotes en día 7+ y caja fuerte `$1300–$1680` en día 9). Mejora visual de salas y fondo sin alterar la matemática de generación: fondo blueprint nocturno con cuadrícula y sombras proyectadas bajo el edificio (`CasinoBackdropLayer`, `z=-50`), temas de suelo diferenciados (alfombra roja clásica, VIP azul zafiro en salas fusionadas, mármol en bóveda de caja fuerte y piedra clara en pasillos), molduras y zócalos de madera/dorado en muros traseros, apliques de latón con luz cálida pulsante, sombras AO de contacto, cenefas doradas en alfombras y umbrales de latón en puertas (`CasinoRoomDetailLayer`, índice `0` bajo actores/overlays) | 5.5, 5.7, 7.2, 7.3, 10, P87, P91 | `Scripts/scenario/casino_atmosphere.gd`, `Scripts/singleton/terrain_generator.gd`, `Scripts/singleton/game_manager.gd` | IA de Samuel · 2026-12-21 |
| S63 | **Caja fuerte obligatoria** para escapar (`escape_heist()` bloqueado y aviso `SALIDA BLOQUEADA` en HUD hasta abrirla); **penalización porcentual por errores** (`-5 %` del botín del día por cada `1.0` de peso de error, tope `-35 %`, mostrada en `HeistResult` y aplicada en `RunManager.advance()`); **campaña de 15 días + Modo Infinito** (`TARGET_DAYS = 15`, `RunEnd` ofrece `CONTINUAR MODO INFINITO (DÍA 16+)` pasando por el Mercado Negro con dificultad creciente hasta `10` guardias / `7` cámaras / `7` arcos y refuerzos en ronda `7` cada `3`); escalado de mapas ajustado (`14..36`, `+2/día`); y arte extra en `CasinoAtmosphere` (molduras sobre pasillos horizontales, pilastras en esquinas, medallones centrales en alfombras y brillo de mármol en bóveda/pasillos). Confirmado por Samuel | 4.1, 4.4, 5.1.3, 5.3, 5.5, 5.7, 7.2, 9.1, P85, P95 | `Scripts/core/run_log.gd`, `Scripts/core/run_manager.gd`, `Scripts/security/security_schedule.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/ui/heist_result.gd`, `Scripts/ui/hud.gd`, `Scripts/ui/pause_menu.gd`, `Scripts/ui/ui_settings.gd`, `Scripts/phases/run_end.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/phases/game_over.gd`, `Scripts/scenario/casino_atmosphere.gd`, `Localization/translations.csv` | IA de Samuel · 2026-12-21 |
| S64 | **Alerta Alta con captura inmediata** (`RunLog.high_alert_threshold()`: `3.0` en D1–15, `2.0` en D16–20, `1.0` en D21+; si un guardia entra en tu zona y tras detectarte el peso acumulado alcanza el umbral, te captura en el acto; mostrado en HUD como `¡ALERTA ALTA!`). **Escalado tipo Balatro en 5 Antes de 3 días** (`SMALL` → `BIG` → `BOSS` en días 3, 6, 9, 12, 15, etiquetados `[JEFE]`/`[BOSS]` en HUD, `SearchPhase` e `InvestPhase`, refuerzos `-1` ronda y caja fuerte `×1.35`) + **Antes infinitos exponenciales** (`Día 16+`: hasta `12G/9C/9D`, refuerzos hasta ronda `5` cada `2` con oleadas dobles desde el día `21+` y caja fuerte `×1.25` por Ante extra). Confirmado por Samuel | 4.1, 5.1.2, 5.1.3, 5.3, 5.5, 5.7, P77, P78, P81, P85, P95 | `Scripts/core/run_log.gd`, `Scenes/npcs/stalker.gd`, `Scripts/security/security_schedule.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/ui/hud.gd`, `Scripts/phases/search_phase.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/ui/ui_settings.gd`, `Localization/translations.csv` | IA de Samuel · 2026-12-21 |
| S65 | **Cámaras de 1 solo tramo** (en salas grandes solo vigilan su `zone_index` y 1 tramo vecino rotativo `pan_zone`, sin cubrir la sala entera ni repetir detección por sala grande; `S51`/`S52` sustituidos); **forzar caja fuerte con ruido gasta 1 turno completo** (`[F]` en `SafeTreasure` consume el turno del jugador y cede el paso a los guardias); y **nuevos adornos de casino** (`cocktail_table.png` y `atm_machine.png` con `DECOR_ROOM_CHANCE = 0.78`, cuadros dorados en muros traseros, alfombra roja con ribete dorado en pasillos, poste VIP en entrada/salida/bóveda y halo cálido en salas fusionadas). Confirmado por Samuel | 4.3, 5.1.2, 7.2, 7.3, 10, P38, P76, P87, P91 | `Scripts/security/security_camera.gd`, `Scripts/security/security_overlay.gd`, `Scripts/phases/search_phase.gd`, `Scripts/interactive/safe_treasure.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/scenario/casino_atmosphere.gd`, `Scripts/ui/hud.gd`, `Scripts/ui/ui_settings.gd`, `Localization/translations.csv` | IA de Samuel · 2026-12-21 |
| S66 | **Tienda ampliada a 21 ítems (14 objetos activos + 7 mejoras permanentes de run)** con iconos pixel-art propios de `32×32` en `Textures/Icons/`: se añaden 4 objetos activos (`granada_cegadora`, `placa_falsa`, `inhibidor_radio`, `baliza_escape`) y 7 mejoras pasivas que persisten el resto de la partida sin ocupar huecos de objetos y se reinician al empezar en día 1 (`zapatillas_fuga` +1 paso/turno, `botas_sigilo` no rompe jarrones y -1 oído de guardias, `guantes_oro` +25 % botín en cajas y lingotes, `cinturon_tactico` 4 huecos `[1]`–`[4]`, `estetoscopio_pro` caja fuerte silenciosa en 1 turno, `identidad_falsa` +1.0 umbral de Alerta Alta y -50 % multas por errores, y `tarjeta_vip` -20 % en compras futuras). `InvestPhase` pasa a mostrar 4 cartas mezclando objetos activos y 1–2 mejoras permanentes (2 en días Jefe) y `TiendaUI` muestra 2 objetos + 1 mejora permanente | 2.4, 4.2, 5.4, 5.6, 9.1, 9.2, P39, P88, P90 | `Scripts/shop/shop_catalog.gd`, `Textures/Icons/icon_*.png`, `Scripts/singleton/game_manager.gd`, `Scripts/player.gd`, `Scripts/core/run_log.gd`, `Scripts/interactive/safe_treasure.gd`, `Scripts/interactive/minor_treasure.gd`, `Scripts/security/breakable_pot_room.gd`, `Scripts/security/security_device.gd`, `Scripts/security/security_camera.gd`, `Scripts/security/motion_detector.gd`, `Scripts/security/security_overlay.gd`, `Scenes/npcs/stalker.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/phases/search_phase.gd`, `Scripts/ui/tienda_ui.gd`, `Scripts/ui/carta_habilidad.gd`, `Scripts/ui/hud.gd`, `Localization/translations.csv` | IA de Álvaro · 2026-12-21 |

### 16.4 Historial de cambios
| Versión | Fecha | Cambios |
|---|---|---|
| 0.1 | 2026-11-26 | Primera versión con huecos |
| 0.2 | 2026-11-26 | Integradas P14–P38, P47, P49; añadidas P74–P87 |
| 0.3 | 2026-11-26 | Integradas P1–P3, P39–P45, P48, P50–P55, P63–P67; añadidas P88–P94 |
| 0.3.1 | 2026-11-26 | Añadida la sección 16.3 de supuestos de diseño de la IA (S1–S7) |
| 0.4 | 2026-11-26 | Eliminada la fase Investigate; la tienda pasa a ser la fase **Invest**. Arte como parte del trabajo (10). Añadidas P95, P96 |
| 0.5 | 2026-11-26 | Generación de salas cambiada a 100% procedural (7.1, 7.3); añadidos supuestos S8–S10 |
| 0.6 | 2026-12-02 | Notas de implementación del prototipo en 7.3 y 12.4; añadidos supuestos S11–S14 (récord persistente, crecimiento por día, filas de tragaperras, NPC a una casilla por segundo) |
| 0.7 | 2026-12-03 | Rediseño de muros de sala y puertas sur (S16), tragaperras de 1×2 (S15) y margen `blank` del horizonte |
| 0.8 | 2026-12-04 | NPC del prototipo a una casilla cada 0,5 s (S14) |
| 0.9 | 2026-12-09 | Muros de sala planos de 1 fila (S17), aberturas de 2 celdas en cualquier lado (S16 revisado) y pasillos de 2 celdas con muros (S18) |
| 0.10 | 2026-12-09 | Vuelta a los muros del preset (banda trasera de 4 filas), rejilla de huecos con salas de 7–20, mapa hasta 112 y 1–4 puertas por sala (S12, S17 y S19 revisados) |
| 0.11 | 2026-12-10 | Tablero cuadrado de salas fijas 5×5, mapa que crece con el número de salas, pasillos de 1 celda, movimiento por habitaciones y cámara fija (S12, S14, S16, S18–S21) |
| 0.12 | 2026-12-11 | Salas duplicadas (14→30), cámara de seguimiento con zoom fijo, mesas de recarga en esquinas inferiores, turnos de 3 pasos con Mayús y 1 NPC por cada 5 salas (S12, S14, S20–S25) |
| 0.13 | 2026-12-11 | HUD con `SCORE` y fuente Micro 5, interacción con E sobre el prop más cercano de la sala y mesa de recarga que consume el turno entero (S26, S27) |
| 0.14 | 2026-12-21 | Visión por salas, radio de ruido, seguridad por día, cámaras, detectores de movimiento y refuerzos (S41–S47; S9, S10, S23 y S32 revisados). S40 queda reservado para la rama `board-layout-tests` |
| 0.15 | 2026-12-21 | Tablero con salas fusionadas y movimiento por guías (S40, S49), tramos como unidad de las reglas (S50) y cámaras de sala entera que repiten detección en salas grandes (S51, S52) |
