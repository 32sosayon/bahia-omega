# Manejo del mundo de bloques

Referencia: [0kzh/minicraft](https://github.com/0kzh/minicraft/tree/9df94aab420a0b5de580c241ffbf108161b7e5de), revisión `9df94aab420a0b5de580c241ffbf108161b7e5de`. Su README declara MIT para el proyecto y documenta por separado las texturas de Mojang. Esta integración reimplementa el comportamiento en GDScript; no incluye código TypeScript ni texturas externas.

- Dos pulsaciones de **W** en 350 ms activan la carrera si se mantiene W. Frenar, soltar W o chocar desactiva la carrera. **Mayús + W** también corre.
- La cámara abre y cierra el campo visual de forma gradual. El salto se activa por pulsación, con un búfer breve al tocar el suelo y menos aceleración en el aire que caminando.
- **1–9** selecciona una ranura visible; rueda cambia el bloque y **Mayús + RePág/AvPág** pasa una página. La selección se conserva al viajar a San Andreas.
- El contorno amarillo sigue el volumen del bloque al alcance, incluso si es una losa o una planta, y se oculta al liberar el cursor.
- **F6** vuelve a San Andreas, **F7** exporta el sector, **N** activa las élitras y **Mayús+Espacio** usa un cohete durante el planeo.

Prueba reproducible en Godot con un directorio de datos temporal: `godot --headless --path . --script tools/test_mcpy_controls.gd` (importar el proyecto primero si no existe la caché).
