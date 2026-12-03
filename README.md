# Isla de recolección — Proyecto final de Graficación

Juego 3D en Godot 4 (renderer Compatibility). Un personaje camina y salta por una isla,
junta 12 gemas en 120 segundos y esquiva 3 bolas de pinchos que recorren curvas.

**Controles:** WASD / flechas mover · Espacio saltar · clic derecho + mouse o Q / E girar la cámara ·
R reiniciar · F1 ver los puntos de control de las curvas.

## Equipo y roles

| Rol | Integrante | Archivos | De qué misión sale |
|---|---|---|---|
| Mundo | Santiago Azael Palacios Sosa | `alumno/mundo.gd`, `alumno/mallas.gd`, `alumno/fractales.gd`, `shaders/toon.gdshader`, `shaders/agua.gdshader` | Misión 13 (mallas), Misión 10 (regla del árbol fractal) |
| Personaje | Cesar Daniel Santiago Servin | `alumno/personaje.gd`, `alumno/matrices3d.gd`, `alumno/camara.gd` | Misión 11 (matrices 4×4), Misión 12 (vista de la cámara) |
| Juego | Felipe Medina Mendoza | `alumno/juego.gd`, `alumno/obstaculos.gd`, `alumno/bezier.gd`, `alumno/bspline.gd`, `alumno/hud.gd`, `alumno/matrices.gd` | Misión 7 (matrices 3×3), Misión 8 (Bézier), Misión 9 (B-spline), Jefe 2 (drones del Rally) |

`main.gd` solo junta las tres partes.

Los archivos de las misiones (`bezier.gd`, `bspline.gd`, `matrices.gd`, `mallas.gd`,
`matrices3d.gd`, `camara.gd`) están tal cual se entregaron en clase.
Al inicio de `mundo.gd`, `personaje.gd`, `juego.gd` y `hud.gd` hay un bloque
**"Qué cambiar"** con lo que se puede modificar en vivo y en qué línea.

## Qué cubre cada unidad

- **U1:** HUD dibujado con primitivas 2D; colores en RGB y HSV (la barra de tiempo pasa de verde a rojo con el tono H).
- **U2:** 2 bolas en curvas Bézier (De Casteljau) y 1 en B-spline cerrada; árboles fractales con regla recursiva.
- **U3:** terreno con malla propia (vértices, normales e índices → ArrayMesh); movimiento normalizado, salto y cámara en perspectiva.
- **U4:** materiales con color, brillo y textura; luz direccional con sombras; shaders propios (toon y agua).
- **U5:** animación por cuadros clave (idle, caminar, salto); todo usa dt; estados jugando, ganaste y perdiste.

## Uso de IA

Se usó Claude (IA de Anthropic) como apoyo para organizar y documentar el código y para
adaptar las misiones al proyecto. Cada integrante revisó y probó su parte.
