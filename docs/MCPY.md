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

## Mundo MCPY integrado

**F6** cambia de San Andreas al mundo MCPY sin reiniciar la ciudad; la ciudad
queda pausada, y al salir recuperas tu posición. Permite caminar, saltar, minar
y colocar los 84 bloques del catálogo. Los cambios se guardan aparte de la
ciudad. En un clon de este código, ejecuta `python3 tools/install_mcpy_example.py`
para instalar la muestra original de 64 sectores de MCPY. Sin muestra se genera
un mundo voxel de Bahía. Si tienes una partida de MCPY, usa
`godot --path . -- --mcpy-save=/ruta/a/save`; se abre en modo lectura y las
ediciones de Bahía se almacenan aparte. **F7** exporta el sector donde estás
a `mcpy_export/` en los datos de usuario de Godot, con el formato
NBT/Gzip `Level.Blocks` de MCPY (16×128×16, nombres base36). Solo se exportan
bloques; no estados de redstone, inventarios, ni entidades. El código adaptado
de particionado y persistencia se atribuye a [MCPY Save](https://github.com/obiwac/python-minecraft-clone/blob/d482ff660326fc9050d86cad5443f83f415eb3db/community/src/save.py).

**F9** alterna HUD completo, mínimo y voxel en San Andreas. **N** abre las
élitras al descender y **Mayús+Espacio** usa un cohete (tres por vuelo).
El avión arcade propio aparece al viajar al aeropuerto con **M → 5**.
Acércate con **E**; W/S acelera o frena, A/D gira, Espacio/Ctrl cambia altura.

## Controles inspirados en Minicraft

Referencia: [0kzh/minicraft, revisión 9df94aa](https://github.com/0kzh/minicraft/tree/9df94aab420a0b5de580c241ffbf108161b7e5de).
En el mundo MCPY, **dos toques a W** activan carrera con un cambio gradual de
campo visual; **1–9** escoge un bloque de la barra y la rueda recorre el
catálogo completo. El contorno indica la pieza apuntada. La adaptación está
escrita en GDScript y no usa el código en JavaScript ni las texturas de Mojang.

El perfil local guarda la apariencia voxel y el bloque seleccionado; el bloque
equipado se comparte entre los dos modos. El estado de vuelo y la edición del
mundo se mantienen separados de los datos originales de San Andreas.
