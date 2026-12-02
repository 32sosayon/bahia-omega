---
name: bahia-godot-modding
description: Diseña, integra o depura un mod autorizado de mundo abierto en Godot sobre Linux, especialmente Bahía Omega y cruces de ciudad con mecánicas voxel. Úsala para portar sistemas jugables, comprobar recursos y verificar arranque, texturas y escenas.
---

# Modding de Bahía en Godot

1. Localiza el checkout y proyecto correctos; revisa rama y cambios locales, versión de Godot, escena real de arranque y el informe previo. Preserva trabajo no relacionado, mapa jugable, guardados y controles. Distingue instalación local, publicación y entrega de artefactos.
2. Define el flujo jugable que debe funcionar (por ejemplo: abrir partida, caminar por la ciudad original, colocar dos bloques persistentes y volver sin perder el mapa). No reemplaces el distrito original por un escenario vacío para ocultar un fallo de carga. Si hay modo autónomo, decláralo como tal y prueba ambos arranques por separado.
3. Antes de integrar contenido consulta [Recursos autorizados y referencias](references/recursos.md). Usa solo recursos propios o con permiso compatible con el destino; si no está claro, usa texturas y mallas originales. Distingue inspiración visual, licencia del código y licencia de cada asset. Usa REA solo como inspección de solo lectura sobre archivos propios o expresamente autorizados; Hydra Launcher no es un motor de mods ni editor de mapas.
4. Integra por capas. Conserva la jerarquía y colisiones de la ciudad; aísla mundo/entrada/inventario voxel y sus guardados. Traduce componentes de otros motores a la API de Godot, no copies el bucle del motor ni asumas que los dos runtimes pueden compartirlo. Verifica nombres RGBA, UV, transparencia y normales en escenas reales, no solo que los archivos existan.
5. Ejecuta la [matriz de pruebas de Linux y Godot](references/qa-linux.md). Para comprobar activos recurrentes, usa `python3 scripts/audit_assets.py /ruta/al/proyecto /ruta/al/manifiesto.json` con el esquema documentado. No apruebes un render que no observaste ni una partida que solo cargó el menú. Distingue claramente importación limpia, humo headless, render inspeccionado, plataforma y modo de datos verificados.
6. Entrega cambios, rutas de arranque, resultados verificables y límites. No descargues juegos comerciales ni sus recursos, uses fuentes de descarga no autorizadas, evadas DRM, ni prepares exploits. No publiques assets privados ni materialices archivos a un equipo sin la autorización correspondiente.
