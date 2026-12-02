# Bahia Omega — GTA SA x Vice City neon (Godot 4.7)

Mundo de San Andreas con ambiente Vice City: tiendas, atracos, banco, mineria, crafteo, pesca,
mascotas, portales DMT, arena de choques, ciclo dia/noche y 9 capitulos de lore.

Teclas: WASD mover | E coche | B tienda | R atracar (mantener) | Q minar (mantener) | Z pescar |
I inventario/crafteo | J diario | P mascota | F6 viaje DMT | F2 arena de choques | M mapa | F1 ayuda.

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

### Comprobación del arranque en Linux

```sh
sh jugar.sh --check                    # importa y ejecuta la autoprueba sin interfaz
sh jugar.sh                            # abre el juego
GODOT=/ruta/Godot_v4.7 sh jugar.sh       # usa otro binario
```

Para el mapa externo, define `BAHIA_GAMEDATA` con la carpeta que contiene `sa/world_meta.json` y `sa/world_chunks/` (respeta las mayúsculas). Si no tienes esos recursos, no definas esa variable: Costa Violeta funciona sin ellos. Para evitar dudas sobre el directorio actual, usa rutas absolutas en `GODOT` y `BAHIA_GAMEDATA`.
