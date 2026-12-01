# #32 — Gemelo digital de la línea de producción (SWI-Prolog)

Extensión del proyecto #32. El simulador en Erlang responde «¿qué está pasando?»; este gemelo responde «¿qué estación nos limita, hasta dónde llega este paro, a quién atiendo primero y por qué?». Es el modelo lógico de la línea: hechos que reflejan su estado y reglas que reflejan cómo se decide.

## Archivos

| Archivo | Qué contiene |
|---|---|
| `hechos.pl` | Escenario inventado: planta, estaciones, buffers, lecturas, eventos y piezas |
| `reglas.pl` | Todas las reglas: 5 situaciones, tres valores (`si / no / no_se_sabe`), `situacion/3`, `decide/3` |
| `servidor.pl` | Servidor web en SWI-Prolog (solo expone consultas) |
| `web/index.html` | Interfaz que consulta el servidor y muestra la decisión con su explicación; no tiene reglas |
| `tests/reglas_tests.pl` | 26 pruebas `plunit`, al menos una por situación |
| `deploy/instalar.sh` | Instala y deja el servicio en AWS (puerto 8081) |
| `design/PROMPT_STITCH.md` | Prompt del diseño de la interfaz en Google Stitch |

## Uso

```bash
swipl -g run_tests -t halt tests/reglas_tests.pl     # pruebas
swipl servidor.pl 8081                               # servidor: http://localhost:8081
```
En servidor: `bash deploy/instalar.sh` (Ubuntu 24.04; abrir el puerto 8081 en el grupo de seguridad).

## Decisiones del estudiante (en un solo lugar: `reglas.pl`)

`umbral(cerca_de_relevar, 0.9)`, `umbral(variacion, 0.10)`, `umbral(discrepancia, 1)`, `umbral(ciclos_sin_salida, 3)` y la **prioridad de atención**: `peso(minuto_de_salida, 1)` y `peso(pieza_en_riesgo, 5)`. Cambiar un peso cambia el veredicto de todos los casos (hay una prueba que lo demuestra).

La documentación completa (situaciones, consultas con respuestas, supuestos y cifras verificadas, Erlang contra Prolog) está en el gist de la entrega.
