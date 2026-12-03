# ====================================================================
#  MAIN · La escena principal (main.tscn):
#
#    Main
#    ├─ Mundo        (Santiago)  alumno/mundo.gd
#    │  └─ Sol, Ambiente, Terreno, TerrenoColision, Agua, Arboles
#    ├─ Personaje    (Cesar)     alumno/personaje.gd
#    │  └─ Colision, Giro/Modelo (piezas), Giro/Animador, Camara
#    ├─ Juego        (Felipe)    alumno/juego.gd
#    │  └─ Gemas, Obstaculos
#    └─ CapaHUD/HUD  (Felipe)    alumno/hud.gd
#
#  Lo que se repite (árboles, gemas y bolas) lo crea cada script a partir de
#  su lista y lo mete en su nodo. Juego y HUD buscan a Mundo y Personaje por
#  su nombre, así que este nodo no hace nada más.
# ====================================================================
extends Node3D
