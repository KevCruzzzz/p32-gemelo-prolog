# Gemelo digital de la línea de producción (#32) — lógica en Prolog

| | |
|---|---|
| **Alumno** | TU NOMBRE COMPLETO · No. Control TU_NUMERO |
| **Materia** | Programación Lógica y Funcional |
| **Profesor** | René Solís Reyes |
| **Proyecto** | #32 Línea de producción, extensión «gemelo digital» del catálogo [tectijuana/erlang-proyectos](https://github.com/tectijuana/erlang-proyectos) |

### Enlaces de la entrega

| Recurso | Enlace |
|---|---|
| Código fuente | [github.com/TU_USUARIO/p32-gemelo-prolog](https://github.com/TU_USUARIO/p32-gemelo-prolog) |
| Gemelo en vivo (AWS EC2) | [http://TU_IP:8081](http://TU_IP:8081) |
| Diseño en Google Stitch | [Ver pantallas](TU_ENLACE_STITCH) |
| Simulador en Erlang (parte 1 del proyecto) | [TU_ENLACE_GIST_ERLANG](TU_ENLACE_GIST_ERLANG) |

---

## 1. Qué es

El simulador en Erlang muestra **qué está pasando** en la línea. El jefe de producción necesita saber **por qué** y **qué hacer**: qué estación limita, hasta dónde llega un paro, a quién atender primero. El gemelo es el modelo lógico de esa línea: **hechos** que reflejan su estado y **reglas** que reflejan cómo se decide. Está escrito en Prolog porque aquí no hay que calcular una cifra de producción: hay que seguir causas a lo largo de una cadena de estaciones, justificar cada conclusión y saber decir «no lo sé».

**📸 Interfaz del gemelo**

![Línea](https://github.com/TU_USUARIO/p32-gemelo-prolog/raw/main/evidencias/04-linea.png)

## 2. Estructura

| Archivo | Contenido |
|---|---|
| `hechos.pl` | Escenario inventado: 8 estaciones, 7 buffers de 5, lecturas, eventos y 18 piezas |
| `reglas.pl` | Todas las reglas y decisiones del dominio |
| `servidor.pl` | Servidor web (solo expone consultas a las reglas) |
| `web/index.html` | Interfaz: consulta y muestra; **ninguna regla vive aquí** |
| `tests/reglas_tests.pl` | 26 pruebas `plunit` |

Vocabulario de hechos: `ahora/1`, `estacion/3`, `buffer/4`, `turno/2`, `modelo_vigente/2`, `ajuste_modelo/3`, `tecnico/2`, `rango/3`, `lectura/4` y `evento/4`. El «ahora» es un hecho (segundos desde el inicio de la ventana), no el reloj del sistema, y no hay azar: la variación de ±10 % entra como datos.

**Condiciones de tres valores.** Las condiciones devuelven `si(Evidencia)`, `no` o `no_se_sabe(Razon)`. Un estado reportado que contradice lo que muestran los buffers, los eventos o un paro vigente da `no_se_sabe`, no una respuesta inventada. Una lectura fuera de rango no produce alertas ni paros.

## 3. Las cinco situaciones

### Situación 1 — El cuello de botella que se mudó
`limitante/2` solo considera a las estaciones que **trabajan** (confirmadas con los buffers): una estación bloqueada o sin piezas también se ve detenida, pero no limita. Si hay un paro, el paro manda.

| Instante | Consulta | Respuesta |
|---|---|---|
| t=300 (modelo m1) | `limitante(300, R)` | `e4` (34 s) |
| t=420 | `limitante(420, R)` | `e2`: la 4 tiene el ciclo más largo pero está **bloqueada**, no se señala |
| t=620 (modelo m2) | `limitante(620, R)` | `e6`: pasa de 31 a 37.2 s, **la ficha dice 31 y manda el ciclo efectivo** |
| t=620 | `cerca_de_relevar(620, L)` | `e4` (34 s) está a menos de 10 % de relevarla |
| t=620 | `alcanza_takt(620, R)` | No: 96.8 piezas/h contra 120 requeridas |
| t=620 | `que_falta(620, C)` | Bajar el ciclo de e6 a menos de 34 s (−3.2 s) para que limite e4; a 30 s o menos para el takt |

### Situación 2 — Tres minutos en la estación 4
`cascada/2` recorre la cadena en los dos sentidos, estación por estación, con el instante de cada efecto, usando los niveles de buffer del momento.

`cascada(paro(e4, 700, 180), Items)`:

| Instante | Efecto |
|---|---|
| 754 s | e3 se bloquea (buffer b3 lleno) |
| 758 s | e5 se queda sin piezas (buffer b4 vacío) |
| 874 s | e2 se bloquea |
| 958 s | el buffer b1 **absorbe** el paro (e1 no se bloquea) |
| 906.8 s | el buffer b5 absorbe el paro (e6 no se queda sin piezas) |

La salida no se detiene: **0 s de salida perdida**. Las otras consultas usan las mismas reglas:

| Pregunta | Consulta | Respuesta |
|---|---|---|
| ¿Qué duración llegaría a la estación 1? | `duracion_para_llegar(paro(e4,700,180), e1, D)` | 258 s |
| ¿Qué buffer agrandar? | `ampliar_para_frenar(paro(e4,700,180), A)` | `b2` de 5 a 6 |
| ¿Y si el paro de 5 min fuera en la 2? | `cascada(paro(e2,700,300), I)` | e3 sin piezas a 727 s, e1 bloqueada a 784 s; el buffer b5 absorbe |
| Mismo paro de 5 min, ¿cuello o no? | `perdida_salida(...)` | en la 6 pierde **274 s** de salida; en la 4, solo **67 s** |

### Situación 3 — Un técnico, dos estaciones detenidas
`decide(Paros, Plan, Explicacion)` prueba los órdenes posibles y los entrega del más barato al más caro (al pedir más soluciones da los demás). Si no hay técnico, devuelve `sin_plan` con el motivo.

La prioridad se declara **una sola vez** en `reglas.pl`: `peso(minuto_de_salida, 1)` y `peso(pieza_en_riesgo, 5)`. El costo es minutos de salida × 1 + piezas en riesgo que escapan × 5.

| Orden | Minutos de salida | Piezas que escapan | Costo |
|---|---|---|---|
| **e6 (calidad), luego e4 (falla de máquina)** | 7.00 | 0 | **7.00** |
| e4, luego e6 | 6.50 | 4 | 26.50 |

**Decisión:** se atiende primero la 6. Se le falla a la 4, que espera 240 s más; el costo es 0.5 min de salida. **Para invertirlo:** si una pieza en riesgo pesara menos de **0.125 minutos** de salida, iría primero la 4 (hay una prueba que lo comprueba al cambiar el peso).

### Situación 4 — La pieza que estaba a medias
`veredicto_pieza/3` reconstruye dónde está cada pieza a partir de lo que entró y salió, y responde `esta(Lugar)`, `no_esta(Motivo)` o `no_se(Razon, ConteoQueLaResuelve)`.

| Pieza | Veredicto |
|---|---|
| p5 | Está en e8 |
| p17 | No está: todavía no ha entrado |
| p11 | No está: retirada por calidad |
| p12 (a medias en e4), p13, p14 | **No se sabe**: contadores discrepantes; un conteo físico lo resolvería |
| p18 | **No se sabe**: trayectoria imposible (salta de la 2 a la 5) |

`e3` reporta una salida de más y `e4` una entrada de menos: el balance global **cuadra**, pero `balance_global/2` responde `cuadra_pero_no_se_da_por_bueno` porque un error tapa al otro. Un **conteo físico que llega tarde** cambia el veredicto sin cambiar las reglas: con `evento(756, conteo_fisico, b3, 1)`, p13 pasa a «está en b3, confirmada por conteo físico». `reanudar/3` responde `verificar_antes` para e4 mientras hay duda, y `ya` cuando llega el conteo.

### Situación 5 — El mismo tiempo, dos veredictos
El tiempo esperado de cada pieza depende del **modelo con que entró** a la estación, incluida la que estaba en proceso al cambiar el modelo (p4 entró a las 472 con m1: espera 31 s). Con 33 s de duración, p4 es normal (modelo m1) y p7 es **anómala** (entró con m2 y debía tardar 37.2 s).

Veredictos por estación a t=620 (`veredicto_tiempo/3`):

| Estación | Veredicto |
|---|---|
| e1, e4, e5, e7 | Normal |
| e2 | **Anómala**: lentitud real (45 s contra 30 s) |
| e3 | Normal: el tiempo largo es espera por bloqueo (b3 lleno), no lentitud |
| e6 | **Anómala**: tardó 33 s y debía tardar 37.2 s; quizá se saltó una operación |
| e8 | **No se sabe**: reporta «procesando» con un paro vigente |

## 4. Por qué no basta un script

| Pregunta | Consulta |
|---|---|
| ¿Qué estación limita ahora? | `limitante(T, R)` |
| ¿Por qué la 4 y no la 6? | `por_que_no(T, E, Razones)` |
| ¿Qué se bloquea o se queda sin piezas con este paro? | `cascada(Paro, Items)` |
| ¿Qué tendría que cambiar para que el paro no llegue a la 1? | `duracion_para_llegar/3`, `ampliar_para_frenar/2` |
| ¿Qué pasa si el paro fuera en la 2? | `cascada(paro(e2, ...), Items)` |

Son cinco consultas sobre las mismas reglas (`pregunta/3` las reúne). En un script, cada una sería una función nueva.

## 5. Pruebas `plunit`

`swipl -g run_tests -t halt tests/reglas_tests.pl` → **26 pruebas, todas pasan**: 5 de la situación 1, 5 de la 2, 4 de la 3, 5 de la 4, 5 de la 5 y 2 del contrato.

**📸 Pruebas en verde**

![plunit](https://github.com/TU_USUARIO/p32-gemelo-prolog/raw/main/evidencias/03-plunit.png)

## 6. Interfaz (Google Stitch)

Se diseñó en Stitch y se implementó para que **solo pregunte al gemelo** y muestre la decisión con su explicación. Muestra la línea con sus buffers y la limitante marcada, la cascada de un paro en orden, los paros pendientes con el orden de atención y a quién se le falla, las piezas en duda con el conteo que las resolvería y la respuesta a «qué falta».

![Stitch](https://github.com/TU_USUARIO/p32-gemelo-prolog/raw/main/evidencias/08-stitch.png)

## 7. Instalación en AWS (paso a paso)

1. **Learner Lab → Start Lab → AWS → EC2**. Se reutiliza la instancia Ubuntu 24.04 ARM o se crea otra (`t4g.small`).
2. **Grupo de seguridad → Reglas de entrada → Editar → Agregar regla**: TCP personalizado, puerto **8081**, origen `0.0.0.0/0`. Sin esa regla la página no carga.
3. **Conectar → Conexión de la instancia EC2 → Conectar** y ejecutar:

```bash
git clone https://github.com/TU_USUARIO/p32-gemelo-prolog.git
cd p32-gemelo-prolog
bash deploy/instalar.sh
```

El script instala SWI-Prolog con `apt`, corre las 26 pruebas, copia los archivos a `/opt/gemelo` y crea el servicio `gemelo` (usuario sin root, arranca solo). Al final imprime `LISTO. Abre en tu navegador: http://IP:8081`.

```bash
sudo systemctl status gemelo --no-pager        # active (running)
curl -s "localhost:8081/api/estado?t=620" | head
```

**📸 Instancia y regla del puerto 8081**

![EC2](https://github.com/TU_USUARIO/p32-gemelo-prolog/raw/main/evidencias/01-aws-ec2.png)
![Puerto 8081](https://github.com/TU_USUARIO/p32-gemelo-prolog/raw/main/evidencias/02-security-group.png)

## 8. API

| Ruta | Respuesta |
|---|---|
| `GET /api/estado?t=620` | Estaciones, buffers, limitante con evidencia, cerca, takt, «qué falta» |
| `GET /api/cascada?estacion=e4&inicio=700&duracion=180` | Cascada en orden, salida perdida, duración hasta e1 y buffer a ampliar |
| `GET /api/dilema?t=760` | Paros pendientes, planes con costo y explicación |
| `GET /api/piezas?t=760` | Veredicto por pieza, balance global y conteo que resuelve cada duda |
| `GET /api/pregunta?n=1..5&t=620` | Las cinco preguntas, con su respuesta |

## 9. Supuestos y cifras verificadas

**Supuestos propios** (el enunciado deja estos datos al estudiante):
- Escala reducida: ventana de 760 s y 18 piezas numeradas, no el turno de 7.5 h ni las 900 unidades.
- Ciclos nominales: e1 28, e2 30, e3 27, e4 34, e5 29, e6 31, e7 26 y e8 32 s (en el rango de 25 a 40 s del original). El modelo m2 suma 20 % a la 6 (37.2 s) desde el segundo 500. Son datos inventados, no de una planta real.
- La situación 3 (un solo técnico, paro por calidad en la 6) es de la extensión: el técnico está junto a la 2, tarda 15 s por estación de distancia, y repara en 180 s (falla de máquina), 150 s (calidad) y 120 s (falta de material). El último instante bueno de la 6 es el segundo 600.
- La cascada supone que cada estación trabaja a su ciclo efectivo y toma los niveles de buffer del instante en que empieza el paro. Los dos paros del dilema se evalúan por separado.
- Las piezas en riesgo que aún están en la línea salen una por ciclo de la estación 8, en orden de llegada.
- Umbrales del estudiante: «cerca de relevar» a 90 % del ciclo limitante, discrepancia de contador de 1 pieza, 3 ciclos sin salida para contradecir «procesando». Una pieza en riesgo pesa 5 minutos de salida.
- Los eventos de las piezas y la historia de la línea son inventados; no provienen de una simulación completa.

**Cifras verificadas.** Las cifras de dominio (8 estaciones, ciclos de 25 a 40 s con ±10 %, buffers de 5, takt de 30 s con 27,000 s netos y 900 unidades, falla de 3 min en la estación 4 y +20 % en la 6) las **comparé con el enunciado original** del repositorio del curso (`problema/readme.md`) y coinciden. El takt lo comprobé por cálculo: 27,000 ÷ 900 = 30 s, y 7.5 h × 3600 = 27,000 s. No se citan cifras de fuentes externas.

## 10. Qué resolví en Erlang y qué en Prolog

En Erlang resolví el **comportamiento**: cada estación es un proceso con sus estados, los buffers son colas acotadas, un supervisor reinicia lo que falla y el estado vive en una tabla ETS para no perder piezas. Eso exige concurrencia y tolerancia a fallas, que es lo que Erlang hace bien. En Prolog resolví el **razonamiento**: seguir causas a lo largo de la cadena, decidir con prioridades declaradas, explicar cada conclusión y decir «no lo sé» cuando los datos se contradicen. Eso es deducir sobre hechos, que es lo que Prolog hace bien y un script no: cada pregunta nueva sería una función nueva. El simulador alimenta al gemelo: el estado de cada proceso se vuelve `lectura(E, estado, V, T)`, el nivel de cada cola `lectura(B, nivel, N, T)` y los paros y reanudaciones `evento/4`.

## 11. Preguntas guía

- **¿Cómo distingue el gemelo una estación lenta de una que solo espera?** `clase/3` confirma el estado reportado con los buffers; `limitante/2` solo compara a las que trabajan, y una estación que espera aparece como `inanicion` o `bloqueada`.
- **¿Dónde queda escrito cuál paro gana?** En `peso/2`, una sola vez, en `reglas.pl`.
- **¿Qué hechos hacen falta para ubicar una pieza a medias y distinguir «no está» de «no sé»?** Las entradas y salidas con su instante, los contadores por estación y los conteos físicos. Sin duda es `esta` o `no_esta`; con contadores que no cuadran es `no_se`.
- **¿Qué parte de la explicación sirve al jefe y qué es ruido?** Sirve la frase con la causa y el instante; es ruido el término de evidencia crudo, que queda en la respuesta de Prolog y no se muestra en la interfaz.
- **¿Qué estados y mensajes de Erlang alimentarían al gemelo?** El estado de cada `gen_statem`, el nivel de cada cola y los eventos de paro y reanudación (sección 10).

## 12. Solución de problemas

| Problema | Causa | Solución |
|---|---|---|
| No abre `IP:8081` | Falta la regla del puerto en el grupo de seguridad | Reglas de entrada → TCP 8081 desde `0.0.0.0/0` |
| La IP cambió | El Learner Lab apaga la VM al terminar la sesión | Start Lab → iniciar la instancia y copiar la nueva IP; el servicio arranca solo |
| `No permission to read file` al abrir la página (error que tuve al desarrollarlo) | `http_reply_file` rechaza rutas absolutas | Usar la opción `unsafe(true)` |
| *(agrega aquí los problemas que realmente te pasen)* | | |

## 13. Seguridad

La llave `.pem` se guardó solo en mi computadora, no se subió al repositorio ni al gist. El servicio corre con un usuario de sistema sin root. Las capturas no muestran credenciales.

## 14. Reflexión

*(Reescribe con tus palabras y con lo que a ti te pasó. Borrador:)*

Lo que más me sorprendió es que el cuello de botella no está en ningún dato: lo deduce una regla. A los 620 s la estación 4 tiene el ciclo más corto en la ficha del modelo nuevo, pero manda la 6, y a los 420 s la 4 tiene el ciclo más largo y no se señala porque está bloqueada. Un `if` que tome el ciclo máximo se equivocaría en los dos casos. La parte más difícil fue decidir qué hace el gemelo cuando los datos se contradicen: aprendí que `no_se_sabe` es una respuesta válida y mejor que inventar.

El dilema del técnico me mostró que la prioridad es una decisión del negocio y no del código: con peso 5 por pieza en riesgo se atiende primero la 6, y con menos de 0.125 iría primero la 4, sin tocar ninguna regla.

## Referencias

- Catálogo del curso y enunciado del #32 (`problema/readme.md`): https://github.com/tectijuana/erlang-proyectos
- SWI-Prolog, manual: https://www.swi-prolog.org/pldoc/doc_for?object=manual
- plunit: https://www.swi-prolog.org/pldoc/man?section=plunit
- Servidor HTTP de SWI-Prolog: https://www.swi-prolog.org/pldoc/man?section=httpserver
