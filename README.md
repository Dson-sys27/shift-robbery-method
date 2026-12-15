Versión de Godot: **4.7.x** (todo el equipo la misma; otra versión reescribe los `.import`).

CONTROLES:

-INICIAR JUEGO : Irse a la escena main y pulsar F6
-MOVERSE (1 sala por paso, 3 pasos por turno) : WASD o flechas
-SIMULAR SIGUIENTE NIVEL : Pulsar F1
-CAMBIO TURNO : Shift
-USAR MÁQUINA DE LA SALA (tragaperras o expendedora) : Pulsar E

PISTAS DE SEGURIDAD EN PANTALLA:

- Sobre cada guardia: `-` patrulla, `?` investiga, `!` te persigue. Su sala se tiñe de ese color: si entras, te ve.
- Anillo verde: tú. Anillo que parpadea: el guardia que se está moviendo.
- `SPOTTED!` y destello rojo: te han visto (suma un error). Si un guardia que ya te perseguía llega a tu sala: `CAUGHT!` y Game Over.
- Arriba: de quién es el turno y los pasos que te quedan; debajo del SCORE, los errores. Las flechas en el borde señalan guardias fuera de cámara.
