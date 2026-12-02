# Cruce jugable: San Andreas + MCPY

## En Grove Street

1. Sal de la glorieta por el lado oeste y busca **Patio de Materiales**. **Ctrl+K** cambia a avatar voxel y activa el equipo de construcción. Si cambiaste de herramienta, pulsa **9**.
2. Mantén el clic izquierdo sobre el tronco, carbón, piedra o arena. No hay pantalla de carga: peatones, autos, mapa y HUD siguen en la misma escena. Al cambiar de blanco o soltar el botón, el progreso se reinicia.
3. Pulsa **I** para ver las recetas. **Mayús+1** convierte troncos en tablones. Clic derecho coloca el bloque seleccionado sobre una cara disponible; no puede atravesar la geometría existente ni colocarse sobre tu cuerpo. Las reservas iniciales del patio son finitas y la extracción queda guardada. En MCPY hay más recursos.
4. **E** junto al arco cruza a MCPY; **F6** sigue funcionando en ambas direcciones. El inventario es el mismo.

El patio usa bloques editables propios. Las casas, calles y geometría original no se vuelven minables. Se mantiene el límite de 24 FPS seleccionable, independiente de la resolución.

## En el mundo de bloques

- La cámara comienza al hombro de un personaje de San Andreas. **V** alterna primera y tercera persona. Busca el buggy junto al inicio; **E** sube o baja, **WASD** maneja y **Espacio** frena. Hay que estar casi detenido y con un lado libre para bajar. Si viajas por **F6** mientras conduces, recuperas el control a pie.
- Lee del paquete local, primero `player` o `cj`, luego `fam1` (peatón de Grove Street). Sin esos archivos usa un personaje original. Ningún modelo comercial de GTA se incluye en el repositorio.
- Se conservan extracción, crafteo, criaturas, élitras y los controles de MCPY.

Referencias creativas: [San Andreas con Minecraft](https://www.youtube.com/watch?v=go1AIaoMamc), [personaje de la ciudad en Minecraft](https://www.youtube.com/watch?v=12hTtLZ6a24&t=10) y [mundo de bloques con elementos de GTA](https://www.youtube.com/watch?v=jwdSdrZD9Xo). Es una implementación propia en Godot, no el mod privado de los videos.

## Aspecto personal
- **Medianoche azul** es el estilo original renovado. **K** en la ciudad recorre el vestuario cuando tienes activado el avatar voxel. **K** en MCPY alterna entre el personaje urbano y tu avatar voxel.
- Para un aspecto propio, usa tu PNG de skin **clásica de Java, 64×64 píxeles**, y guárdalo como `skin.png` en la carpeta de datos de Godot del juego. El primer estilo voxel lee el PNG local con su segunda capa y las articulaciones. No descarga ni comparte el archivo. Las skins de brazos delgados y el formato antiguo 64×32 no están incluidos.
- [Guía de aspectos personalizados de Minecraft: Java Edition](https://help.minecraft.net/hc/es-es/articles/4408894664461-minecraft-skins-for-java-edition).

### Colección ZYON

Tres personajes jugables originales inspirados en [el canal ZYON](https://www.youtube.com/@32sosayon/videos):
- **ZYON · Calle 32**: chaqueta deportiva oscura, franjas y doble cadena, inspiradas en el vestuario urbano.
- **Pulso Dembow**: audífonos, ropa de productor y un medidor de textura dorada, inspirado en el proceso musical.
- **Umbral Ω**: abrigo de hombros asimétricos y contorno de portal, inspirado en los visuales de realidades cruzadas.

Usa **K** para recorrer los estilos en San Andreas. En MCPY, **K** alterna el modelo urbano y voxel, y **Mayús+K** recorre los estilos voxel. El aspecto elegido se comparte. Son diseños originales, no retratos ni atuendos de marcas o de otros juegos.
