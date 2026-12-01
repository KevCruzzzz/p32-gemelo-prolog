# Prompt para Google Stitch (modo Web) — Gemelo digital de la línea de producción

Pega esto completo en Stitch:

Diseña la interfaz web de un gemelo digital de una línea de manufactura de una maquiladora de Tijuana, para el jefe de producción. La interfaz solo le hace preguntas al modelo y muestra la decisión con su explicación; no calcula nada. Tema oscuro, limpio, todo en español, legible en celular y escritorio. Colores de estado: verde = trabajando, azul = sin piezas (inanición), ámbar = bloqueada o estación limitante, rojo = paro, gris = "no se sabe" (dato dudoso).

Pantallas:
1. Línea y decisión: selector de instante en la parte superior (chips: antes del cambio de modelo, estación 4 bloqueada, tras el cambio de modelo, dos paros). Debajo, la línea de 8 estaciones en serie como tarjetas conectadas por flechas, con un buffer de 5 casillas entre cada par (casillas discontinuas cuando el nivel es dudoso). Cada tarjeta muestra estado reportado, clase confirmada, ciclo efectivo contra nominal y veredicto de tiempo (normal, anómala, no se sabe). La estación limitante lleva la etiqueta "Limitante" en ámbar y las cercanas "Cerca". Abajo, dos paneles: "Qué estación limita y por qué" (con la evidencia) y "Qué falta para que cambie".
2. Cascada de un paro: formulario (estación, segundo de inicio, duración) y una línea de tiempo vertical en orden con cada efecto: estación que se bloquea, estación que se queda sin piezas, buffer que absorbe. Muestra si la salida se detiene o solo baja, cuánto dura el paro que llegaría a la estación 1 y qué buffer ampliar. Botón "Y si fuera un paro de 5 minutos en la estación 2".
3. Paros pendientes y orden de atención: dos paros que piden al mismo técnico (falla de máquina en la 4 y calidad en la 6). Tarjetas de plan: la recomendada en verde con su costo, a quién se le falla y cuánto espera, y el plan alternativo con su costo. Incluye la frase "para invertir el orden, una pieza en riesgo tendría que pesar menos de X".
4. Piezas en duda: balance global de entradas y salidas con una alerta cuando un faltante y un sobrante se compensan, y una tabla con pieza, veredicto (está, no está, no se sabe) y qué conteo físico la resolvería.
