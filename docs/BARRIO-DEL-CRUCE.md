# Barrio del Cruce

Reinterpretación original de la dirección ciudad + bloques de las referencias de [Papulucca](https://www.youtube.com/watch?v=VyIIVC6gmiI) y [Bananirou](https://www.youtube.com/watch?v=X0ZunzJny7U&t=1698s). Las referencias no se incluyen como código o arte y no se afirma copiar sus mods.

- El barrio nace al lado de la calle en Costa Violeta; en San Andreas busca una parcela plana cerca del área inicial, anda en el mapa real y no sustituye sus recursos.
- La casa, el arbolado y el piso se agrupan por material para evitar cientos de llamadas separadas. Las paredes, árboles y bloques extraíbles tienen colisiones. Las decoraciones no se minan; los montones de madera y roca sí.
- Los materiales, recetas y bloques colocados se guardan con el sistema existente. Los montones de este barrio tienen un archivo separado, sin borrar el registro del patio anterior.
- Se probó con Godot 4.7.2 en Linux. El ejercicio comprueba arranque, parcela, avatar, colisión de bloques, dos golpes para madera, inventario, cuatro tablones por tronco, colocar/retirar y retorno del portal. Se probaron Costa Violeta y el mapa de San Andreas con datos locales ya preparados. No se incluyen esos datos en el ZIP ni en la rama.
- Si aparece la ciudad anterior, estás abriendo la copia vieja. Usa esta descarga, y abre desde su propia carpeta con **./jugar.sh**.

La skill opcional en extras/bahia-godot-modding resume análisis de recursos locales, herramientas y QA.
