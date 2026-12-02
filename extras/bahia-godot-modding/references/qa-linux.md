# QA reproducible: Linux y Godot

1. Fija Godot y renderizador del proyecto. Prepara una copia de prueba o worktree, sin reutilizar `.godot` ni `user://` reales. Conserva datos originales aprobados donde el proyecto espere; no borres ni copies activos comerciales al paquete.
2. Importa con `godot --headless --path /ruta/copia --editor --import`. Verifica la salida y busca errores de importación, parseo, recursos/PCK o dependencias. Haz fallar la comprobación ante errores relevantes aunque el proceso devuelva 0.
3. Humo: usa la escena de entrada real; valida que la escena llegó a partida, hay cámara, jugador, suelo y colisión, y que la ruta de mapa esperada quedó activa. Si existe prueba del proyecto, ejecútala; si no, crea una pequeña escena/suite aislada. Impón timeout y recoge salida. No se puede inferir la calidad visual de una ejecución `--headless`.
4. QA visual: renderiza con un display real o virtual compatible, en un proceso distinto del humo headless. Si existe un helper mantenido del repo úsalo; en otro caso usa una escena de prueba que guarde `get_viewport().get_texture().get_image()` después de calentar el render, y nunca sobre un frame headless. Inspecciona al menos entrada de ciudad, una escena nocturna, y la interacción voxel cambiada. Registra renderizador, encuadre y si el display o la GPU impidieron la captura. No presentes una captura de otro mapa o rama como resultado.
5. Regresiones: circulación original, colisiones, reinicio y recarga del guardado, ida y retorno entre ciudad y sistema voxel; si una entidad nueva afecta daño, verifica una recepción de daño y una condición que deba impedirlo. No anuncies FPS estables sin medición en equipo objetivo. La compilación Android no implica instalación ni prueba táctil.
6. Antes de publicar o empaquetar, inspecciona la lista de archivos. Excluye `.godot/`, modelos privados, cachés, credenciales y archivos con permisos incompatibles. No sustituyas el APK/entorno principal con una edición no validada.

## Comprobación de recursos estáticos

Guarda el JSON de configuración donde convenga. El script solo lee y no resuelve rutas con symlink. Los hashes son opcionales y deben venir de una fuente conocida. Ejemplo:

```json
{
  "assets": [
    {"path": "assets/voxels/basalto.png", "format": "png"},
    {"path": "scenes/ciudad.tscn", "format": "file"}
  ]
}
```

`format` admite `file`, `png`, `ogg`, `wav` o `json`. Incluye `sha256` cuando una integración depende de una versión exacta. Códigos: 0 todos presentes/válidos, 1 falta o falla algún archivo, 2 manifiesto no válido. La prueba lee firmas de cabecera (no decodifica imágenes ni audio) y JSON válido, pero no reemplaza la importación y el render de Godot.
