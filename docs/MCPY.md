# Catálogo de construcción MCPY

Referencia: [Obiwac, python-minecraft-clone](https://github.com/obiwac/python-minecraft-clone/tree/d482ff660326fc9050d86cad5443f83f415eb3db/community), revisión `d482ff660326fc9050d86cad5443f83f415eb3db`, [catálogo de origen](https://github.com/obiwac/python-minecraft-clone/blob/d482ff660326fc9050d86cad5443f83f415eb3db/community/data/blocks.mcpy). Copyright (c) 2020 Obiwac, MIT: [aviso](third_party/MCPY-MIT.txt).

Bahía Omega conserva los IDs de 0 a 21 y añade los 84 tipos de bloques de ese catálogo como IDs 22–105. Puede usarse en el mapa original con **9 → Tab**, clic derecho para colocar y clic izquierdo para quitar. RePág/AvPág recorre bloques desde el mismo espacio; con Mayús avanza diez. Los modelos geométricos, las texturas de píxeles y colores de esta integración se generan en Godot; no se copia el paquete de texturas o audio de MCPY.

Los bloques con formas especiales incluyen losas, escaleras, cultivos, plantas, antorchas, letreros, barandas de riel, placas, nieve, cactus, compuertas y líquidos no sólidos. El guardado de construcciones de Bahía es JSON local con IDs versionados, no es un formato NBT compatible con Minecraft/MCPY. Agua/lava, redstone y rieles se colocan como decoraciones; no simulan flujo, circuitos ni vagonetas. La edición de carteles, almacenamiento de cofres, fundición y aparición de mobs de su bloque de spawner tampoco forman parte de este catálogo. MCPY organiza los mobs como lección pendiente en su README y su implementación de entidades contiene el jugador y una clase base; no proporciona un paquete de mods, Wither, dragones ni un inventario de herramientas completo para copiar.

Prueba sin interferir con una partida (Linux):

```sh
tmp=$(mktemp -d)
XDG_DATA_HOME="$tmp" godot --headless --editor --path . --import
XDG_DATA_HOME="$tmp" godot --headless --path . --script tools/test_voxel_catalog.gd
```
