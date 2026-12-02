# Bahia Omega — GTA SA x Vice City neon (Godot 4.7)

Mundo de San Andreas con ambiente Vice City: tiendas, atracos, banco, mineria, crafteo, pesca,
mascotas, portales DMT, arena de choques, ciclo dia/noche y 9 capitulos de lore.

Teclas: WASD mover | E coche | B tienda | R atracar (mantener) | Q minar (mantener) | Z pescar |
I inventario/crafteo | J diario | P mascota | F6 viaje DMT | F2 arena de choques | M mapa | F1 ayuda.

## Barrio del Cruce · ciudad y bloques al mismo tiempo

Este juego **arranca mirando al Barrio del Cruce**: casa escalonada, árboles de cubos, plaza, piedra y madera minable junto a los autos y peatones. No exige entrar en un menú ni atravesar el portal para ver bloques. Esta edición activa el avatar voxel y el catálogo al iniciar. En **Ctrl+K** puedes volver al avatar urbano; **E** sigue sirviendo para conducir o cruzar el portal cuando estás junto a él.

- **WASD** moverte; **clic izquierdo** minar piezas interactivas; **clic derecho** colocar lo que tengas.
- **9** recupera el catálogo de bloques, **Tab** lo abre. **I** muestra recetas; **Mayús+1** fabrica tablones con madera. **F6** cruza al bioma y vuelve.
- **--city-classic** arranca sin el avatar voxel ni el encuadre inicial del distrito.
- **--check-crossing** prueba Linux en datos de usuario temporales. Si aportas datos válidos de San Andreas, añade **--expect-sa** para verificar ese modo explícitamente.

Se conservan el mapa y los guardados previos. El barrio usa piezas y texturas originales. No redistribuye datos comerciales de GTA, mods de los videos, ni Minecraft. Más en [Barrio del Cruce](docs/BARRIO-DEL-CRUCE.md).

## Jugar en una descarga limpia

Abre `project.godot` con Godot 4.7 y pulsa **F5**. En Windows también puedes usar `JUGAR_GTA_SA_GTA6.bat`; en Linux, `sh jugar.sh`. Si tu binario no está en el PATH, configura la variable `GODOT` con su ruta.

Sin recursos externos, el juego arranca en **Costa Violeta**: el mapa incluido genera calles, 24 edificios, palmeras y farolas. Los autos y personajes utilizan sus versiones procedurales. No descarga nada. Las capturas históricas de este repositorio corresponden a otras configuraciones.

Para el modo de mapa completo, aporta tus recursos preparados en `gamedata/`, o señala su carpeta con `BAHIA_GAMEDATA`. Se esperan `sa/world_meta.json`, `sa/world_chunks/`, y, según la versión instalada, `sa_paths.json` y `gta/`. Los cinco `data_chunk_*.bin` no están referenciados por el juego y no sustituyen a esos recursos. No son necesarios para jugar Costa Violeta.

Prueba local:
```sh
godot --headless --path . --import
godot --headless --path . -- --selftest
```
El informe de la prueba indica el modo utilizado y se escribe en la carpeta de datos de usuario de Godot. Un código de salida distinto de cero significa que no pasó.

## Actualización: interfaz y ciudad

- **F9 / botón HUD:** alterna entre vista completa y mínima; los avisos de interacción siguen disponibles. **F10:** ajustes de video. **F11:** alterna el límite de FPS (24, 30, 40, 60 o sin límite). La resolución interna es independiente: empieza en 100%. Un límite no garantiza ese rendimiento si el equipo no puede sostenerlo.
- **F5:** inicia la ruta **Postales de Los Santos**. Acércate a los tres puntos y pulsa **O** en cada uno. Puedes usar el viaje rápido de **M**. Las capturas quedan en la carpeta local de datos de Godot, en `postales/`.
- **L**, dentro de un auto: boletín de Radio Bahía con avisos locales de clima y patrullas.
- El viaje rápido busca suelo cercano al punto previsto y evita colocar al jugador muy por encima de la calle. Si faltan datos, busca un punto conocido.
- Las animaciones ajustan los pasos a la velocidad y apoyan el pie durante la zancada; se probaron tres esqueletos originales.

Postales y boletines son adaptaciones originales para Bahía Omega, inspiradas en [los lugares de Leonida](https://www.rockstargames.com/VI/only-in-leonida), [las postales oficiales](https://www.rockstargames.com/VI/downloads/artwork-wallpapers) y [la radio de GTA VI](https://www.rockstargames.com/newswire/article/o3982oa93a23k4/the-music-of-grand-theft-auto-vi-in-game-radio-stations). No incluyen el mapa, código, personajes ni música de GTA VI.

## Actualización: noche, NPC y construcción

- **F8:** cambia entre los looks; el preset **Noche natural** y el ciclo de 24 h usan luz ambiental más neutra y farolas cálidas. Se retiraron los adornos de neón añadidos a Grove Street.
- **NPC:** diálogos y subtítulos chilenos. Prioriza voz del sistema `es-CL`, después otras voces de español latinoamericano; no usa inglés como reemplazo.
- **Construcción:** selecciona el slot **9**, abre el catálogo con **Tab**, coloca con clic derecho y retira con clic izquierdo. RePág/AvPág o corchetes cambian el bloque. Conserva los bloques preexistentes. El catálogo de MCPY se porta como piezas de construcción; no añade redstone, automatización, mods de Python ni inventario del juego oficial.
- **Jefes:** **F4** invoca al dragón; **F12** invoca al Espectro, una criatura original inspirada en el Wither. Se invoca un jefe a la vez. Ambos reciben y causan daño dentro del juego.

En Linux, el proyecto también detecta automáticamente los archivos del mapa original ya instalados en la carpeta de datos de Godot para Bahía Omega. Este código fuente no vuelve a distribuir el mapa comercial.

## v1.5 (arreglos y vida)
- Coches: frenada real (25 m/s a 0 en ~2,7 s / 33 m; antes 8,5 s / 109 m), aceleracion repartida entre las ruedas motrices
  (antes se multiplicaba x4), volante suavizado, choques menos letales y el coche arde ~4,5 s antes de explotar (da tiempo a salir con E).
- Combate: retroceso de camara que se recupera solo, dispersion que crece en rafaga, ayuda de punteria suave hacia enemigos en la mira.
- Personaje: cara con ojos que parpadean, camisa hawaiana procedural, cinturon, suelas, pelo con volumen; saltos, aterrizaje y respiracion.
- Vida: eventos callejeros cada ~25 s (musico con publico, paseo de perro, coche averiado, fuegos artificiales, control policial, ademas de atracos, peleas, persecuciones, fiestas y accidentes).
- Nubes de cubos al estilo Craft (https://github.com/fogleman/craft, MIT, (c) Michael Fogleman); implementacion propia en `scripts/craft_clouds.gd`.
- Bug: `SAMap._process` fallaba al leer un trozo ya descargado ("previously freed instance").
- Herramientas de prueba en `tools/`: `car_test.gd` (mide aceleracion/frenada/giro/choque), `char_shot.gd` (captura del personaje), `clouds_test.gd`.
- Interiores: [T] junto a una tienda 24/7, el banco o Ammu-Nation para entrar. Dentro: estantes, mostrador y dependiente que te mira y se asusta; mantener [R] cerca del mostrador = atraco (mas rapido que fuera); [B] compra/vende; [T] cerca de la puerta azul = salir. Codigo: `scripts/interiors.gd`.

## Mundo MCPY y vuelo

**F6** cambia entre San Andreas y el mundo MCPY; **F9** incluye HUD voxel en San Andreas. **N** activa élitras al descender y **Mayús+Espacio** usa un cohete. Viaja con **M → 5** al avión original de Bahía Omega. Consulta [los detalles del mundo MCPY](docs/MCPY.md).

## Avatar voxel y vuelo sobre San Andreas

En San Andreas, **Ctrl+K** alterna el personaje cúbico sin cambiar el mapa ni
reiniciar la partida. **K** recorre seis apariencias originales cuando el avatar
voxel está activo. **N** permite despegar del suelo en ese modo: usa uno de los
tres cohetes. Inclina el mouse para dirigir el planeo y usa **Mayús+Espacio**
para gastar otro cohete; aterrizar los repone. El personaje normal conserva el
despliegue de élitras al descender. **F9** controla el HUD independientemente
y **F6** sigue abriendo el mundo de bloques.

### Supervivencia voxel (Linux)

Consulta [controles, recetas, criaturas y pruebas](docs/SURVIVAL.md).

### Cruce jugable entre San Andreas y MCPY

Consulta [minería en Grove Street, el portal y el buggy](docs/CROSSOVER.md).
