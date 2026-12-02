# Recursos autorizados y referencias

## Fuentes y límites

- [Hydra Launcher](https://github.com/hydralauncher/hydra): plataforma externa de biblioteca/arranque. No importa mapas en Godot, no traduce modelos y no sustituye herramientas de empaquetado, auditoría ni distribución. Si se menciona Hydra, no uses sus fuentes de descarga para conseguir juegos o archivos del mod.
- [REA](https://github.com/morluto/rea): referencia para inspección de binarios locales. Antes de ejecutarlo verifica publicación/documentación de origen, versión y alcance. Permite solo análisis local de lectura sobre aquello que el usuario posea y esté autorizado a inspeccionar: inventario, huella y descripción estructural. No instales scripts no revisados, subas binarios, extraigas material sin permiso, generes PoC ni pruebes vulnerabilidades. Si no está instalado, `file`, `sha256sum` y el listado de un archivo ya autorizado suelen bastar para un inventario. No deduzcas permiso de redistribución de un archivo meramente accesible.
- El [tutorial Python de obiwac](https://github.com/obiwac/python-minecraft-clone) puede informar chunks, mallas, guardado y colocación/rotura. No presupongas que incluye todos los mods, dragones o Wither en el commit estudiado. Lee el árbol, fija el commit, verifica licencia por asset y documenta qué se reimplementó y qué no. No reutilices texturas tomadas de un juego comercial por defecto.

## Vídeos entregados por el usuario

- [Referencia audiovisual 1](https://www.youtube.com/watch?v=VyIIVC6gmiI).
- [Referencia audiovisual 2, desde 28:18](https://www.youtube.com/watch?v=X0ZunzJny7U&t=1698).

Esta ficha no certifica el contenido ni una transcripción accesible. Consulta el fragmento o transcripción autorizada al usar esta referencia. Si está bloqueado o no hay transcripción, conserva URL y tiempo e informa el límite; no atribuyas ideas ni afirme que se ha visto. Cuando se pueda observar, registra: URL/hora, comportamiento visible, objetivo que se quiere adaptar, equivalente original en Godot y una prueba de aceptación. Un vídeo no concede permisos sobre código o assets que muestra.

## Inventario mínimo

Por recurso: función en la escena, ruta relativa, origen/autor, permiso, revisión o digest, dependencias y destino (local o redistribuible). Los registros públicos no deben contener rutas personales, material con uso local exclusivo ni secretos. Los recursos nuevos deben tener geometría/material perceptibles de día y de noche; comprueba UV, filtrado y textura faltante en el renderizador local.
