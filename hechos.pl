%% hechos.pl -- Gemelo digital de la linea de produccion (#32). ESCENARIO INVENTADO.
%% Tiempos en segundos desde el inicio de la ventana. Nada de reloj del sistema ni azar:
%% el 'ahora' y la variacion de +-10 % entran como hechos.

:- dynamic evento/4, lectura/4, ahora/1, tecnico/2.
:- discontiguous evento/4.

%% ---------- Planta ----------
ahora(760).
turno(27000, 900).                 % 7.5 h netas y 900 unidades -> takt 30 s
modelo_inicial(m1).
modelo_vigente(m2, 500).
ajuste_modelo(m2, e6, 20).   % el modelo m2 alarga 20 % el ciclo de la estacion 6
tecnico(t1, e2).                    % un solo tecnico, ahora junto a la estacion 2
rango(nivel_buffer, 0, 5).
rango(contador, 0, 1000).

%% estacion(Id, Orden, CicloNominal): ciclos dentro de 25-40 s
estacion(e1, 1, 28).
estacion(e2, 2, 30).
estacion(e3, 3, 27).
estacion(e4, 4, 34).
estacion(e5, 5, 29).
estacion(e6, 6, 31).
estacion(e7, 7, 26).
estacion(e8, 8, 32).

%% buffer(Id, Origen, Destino, Capacidad)
buffer(b1, e1, e2, 5).
buffer(b2, e2, e3, 5).
buffer(b3, e3, e4, 5).
buffer(b4, e4, e5, 5).
buffer(b5, e5, e6, 5).
buffer(b6, e6, e7, 5).
buffer(b7, e7, e8, 5).

%% ---------- Datos del ejercicio (inventados) ----------
tiempo_reparacion(falla_maquina, 180).   % la falla de 3 min del escenario
tiempo_reparacion(calidad, 150).
tiempo_reparacion(falta_material, 120).
traslado_por_estacion(15).               % el tecnico tarda 15 s por estacion de distancia
ultimo_ok(e6, 600).                      % ultimo instante en que se sabe que la 6 estaba bien

%% ---------- Lecturas: lectura(Entidad, Variable, Valor, Segundo) ----------
% t=300: modelo m1, la 4 manda (aguas arriba bloqueadas, aguas abajo sin piezas)
lectura(e1, estado, bloqueada, 300).
lectura(e2, estado, bloqueada, 300).
lectura(e3, estado, bloqueada, 300).
lectura(e4, estado, procesando, 300).
lectura(e5, estado, esperando, 300).
lectura(e6, estado, esperando, 300).
lectura(e7, estado, esperando, 300).
lectura(e8, estado, esperando, 300).
lectura(b1, nivel, 5, 300).
lectura(b2, nivel, 5, 300).
lectura(b3, nivel, 5, 300).
lectura(b4, nivel, 0, 300).
lectura(b5, nivel, 0, 300).
lectura(b6, nivel, 0, 300).
lectura(b7, nivel, 0, 300).
% t=420: la 4 (ciclo mas largo) esta bloqueada porque la 5 tuvo un paro corto
lectura(e1, estado, procesando, 420).
lectura(e2, estado, procesando, 420).
lectura(e3, estado, procesando, 420).
lectura(e4, estado, bloqueada, 420).
lectura(e5, estado, procesando, 420).
lectura(e6, estado, esperando, 420).
lectura(e7, estado, esperando, 420).
lectura(e8, estado, esperando, 420).
lectura(b1, nivel, 2, 420).
lectura(b2, nivel, 2, 420).
lectura(b3, nivel, 2, 420).
lectura(b4, nivel, 5, 420).
lectura(b5, nivel, 0, 420).
lectura(b6, nivel, 0, 420).
lectura(b7, nivel, 0, 420).
% t=620: despues del cambio de modelo. el nivel de b7 llega fuera de rango (9) y la 8 reporta 'procesando' con paro vigente
lectura(e1, estado, procesando, 620).
lectura(e2, estado, procesando, 620).
lectura(e3, estado, bloqueada, 620).
lectura(e4, estado, procesando, 620).
lectura(e5, estado, procesando, 620).
lectura(e6, estado, procesando, 620).
lectura(e7, estado, procesando, 620).
lectura(e8, estado, procesando, 620).
lectura(b1, nivel, 2, 620).
lectura(b2, nivel, 1, 620).
lectura(b3, nivel, 5, 620).
lectura(b4, nivel, 2, 620).
lectura(b5, nivel, 3, 620).
lectura(b6, nivel, 0, 620).
lectura(b7, nivel, 9, 620).
% t=690: niveles justo antes de la falla de la 4
lectura(b1, nivel, 2, 690).
lectura(b2, nivel, 1, 690).
lectura(b3, nivel, 3, 690).
lectura(b4, nivel, 2, 690).
lectura(b5, nivel, 4, 690).
lectura(b6, nivel, 1, 690).
lectura(b7, nivel, 0, 690).
% t=760: la 4 en falla, la 6 detenida por calidad, la 8 reanudo a los 745
lectura(e1, estado, procesando, 760).
lectura(e2, estado, procesando, 760).
lectura(e3, estado, procesando, 760).
lectura(e4, estado, falla, 760).
lectura(e5, estado, esperando, 760).
lectura(e6, estado, falla, 760).
lectura(e7, estado, esperando, 760).
lectura(e8, estado, procesando, 760).
lectura(b1, nivel, 0, 760).
lectura(b2, nivel, 0, 760).
lectura(b3, nivel, 1, 760).
lectura(b4, nivel, 0, 760).
lectura(b5, nivel, 0, 760).
lectura(b6, nivel, 0, 760).
lectura(b7, nivel, 5, 760).
% Contadores medidos a los 755 s (entradas y salidas acumuladas por estacion)
lectura(e1, entradas, 17, 755).
lectura(e1, salidas, 16, 755).
lectura(e2, entradas, 16, 755).
lectura(e2, salidas, 14, 755).
lectura(e3, entradas, 14, 755).
lectura(e3, salidas, 14, 755).
lectura(e4, entradas, 11, 755).
lectura(e4, salidas, 11, 755).
lectura(e5, entradas, 12, 755).
lectura(e5, salidas, 11, 755).
lectura(e6, entradas, 11, 755).
lectura(e6, salidas, 10, 755).
lectura(e7, entradas, 10, 755).
lectura(e7, salidas, 10, 755).
lectura(e8, entradas, 5, 755).
lectura(e8, salidas, 4, 755).

%% ---------- Eventos: evento(Segundo, Tipo, Entidad, Detalle) ----------
evento(500, cambio_modelo, planta, m2).
evento(565, paro, e8, falta_material).
evento(745, reanuda, e8, falta_material).
evento(700, paro, e4, falla_maquina).
evento(730, paro, e6, calidad).
evento(730, rechazo_calidad, e6, p11).

%% Piezas del lote: lote(P). Para cada pieza, entra/sale por estacion.
lote(p1).
lote(p2).
lote(p3).
lote(p4).
lote(p5).
lote(p6).
lote(p7).
lote(p8).
lote(p9).
lote(p10).
lote(p11).
lote(p12).
lote(p13).
lote(p14).
lote(p15).
lote(p16).
lote(p17).
lote(p18).
% p1
evento(213, entra, p1, e1).
evento(241, sale, p1, e1).
evento(241, entra, p1, e2).
evento(271, sale, p1, e2).
evento(271, entra, p1, e3).
evento(298, sale, p1, e3).
evento(298, entra, p1, e4).
evento(332, sale, p1, e4).
evento(332, entra, p1, e5).
evento(361, sale, p1, e5).
evento(361, entra, p1, e6).
evento(392, sale, p1, e6).
evento(392, entra, p1, e7).
evento(418, sale, p1, e7).
evento(418, entra, p1, e8).
evento(450, sale, p1, e8).
% p2
evento(250, entra, p2, e1).
evento(278, sale, p2, e1).
evento(278, entra, p2, e2).
evento(308, sale, p2, e2).
evento(308, entra, p2, e3).
evento(335, sale, p2, e3).
evento(335, entra, p2, e4).
evento(369, sale, p2, e4).
evento(369, entra, p2, e5).
evento(398, sale, p2, e5).
evento(398, entra, p2, e6).
evento(429, sale, p2, e6).
evento(429, entra, p2, e7).
evento(455, sale, p2, e7).
evento(455, entra, p2, e8).
evento(487, sale, p2, e8).
% p3
evento(287, entra, p3, e1).
evento(315, sale, p3, e1).
evento(315, entra, p3, e2).
evento(345, sale, p3, e2).
evento(345, entra, p3, e3).
evento(372, sale, p3, e3).
evento(372, entra, p3, e4).
evento(406, sale, p3, e4).
evento(406, entra, p3, e5).
evento(435, sale, p3, e5).
evento(435, entra, p3, e6).
evento(466, sale, p3, e6).
evento(466, entra, p3, e7).
evento(492, sale, p3, e7).
evento(492, entra, p3, e8).
evento(524, sale, p3, e8).
% p4
evento(324, entra, p4, e1).
evento(352, sale, p4, e1).
evento(352, entra, p4, e2).
evento(382, sale, p4, e2).
evento(382, entra, p4, e3).
evento(409, sale, p4, e3).
evento(409, entra, p4, e4).
evento(443, sale, p4, e4).
evento(443, entra, p4, e5).
evento(472, sale, p4, e5).
evento(472, entra, p4, e6).
evento(505, sale, p4, e6).
evento(505, entra, p4, e7).
evento(531, sale, p4, e7).
evento(531, entra, p4, e8).
evento(563, sale, p4, e8).
% p5
evento(357, entra, p5, e1).
evento(385, sale, p5, e1).
evento(385, entra, p5, e2).
evento(415, sale, p5, e2).
evento(415, entra, p5, e3).
evento(442, sale, p5, e3).
evento(442, entra, p5, e4).
evento(476, sale, p5, e4).
evento(476, entra, p5, e5).
evento(505, sale, p5, e5).
evento(505, entra, p5, e6).
evento(542, sale, p5, e6).
evento(542, entra, p5, e7).
evento(568, sale, p5, e7).
evento(745, entra, p5, e8).
% p6
evento(394, entra, p6, e1).
evento(422, sale, p6, e1).
evento(422, entra, p6, e2).
evento(452, sale, p6, e2).
evento(452, entra, p6, e3).
evento(479, sale, p6, e3).
evento(479, entra, p6, e4).
evento(513, sale, p6, e4).
evento(513, entra, p6, e5).
evento(542, sale, p6, e5).
evento(542, entra, p6, e6).
evento(579, sale, p6, e6).
evento(579, entra, p6, e7).
evento(605, sale, p6, e7).
% p7
evento(433, entra, p7, e1).
evento(461, sale, p7, e1).
evento(461, entra, p7, e2).
evento(491, sale, p7, e2).
evento(491, entra, p7, e3).
evento(518, sale, p7, e3).
evento(518, entra, p7, e4).
evento(552, sale, p7, e4).
evento(552, entra, p7, e5).
evento(581, sale, p7, e5).
evento(581, entra, p7, e6).
evento(614, sale, p7, e6).
evento(614, entra, p7, e7).
evento(640, sale, p7, e7).
% p8
evento(466, entra, p8, e1).
evento(494, sale, p8, e1).
evento(494, entra, p8, e2).
evento(524, sale, p8, e2).
evento(524, entra, p8, e3).
evento(551, sale, p8, e3).
evento(551, entra, p8, e4).
evento(585, sale, p8, e4).
evento(585, entra, p8, e5).
evento(614, sale, p8, e5).
evento(614, entra, p8, e6).
evento(651, sale, p8, e6).
evento(651, entra, p8, e7).
evento(677, sale, p8, e7).
% p9
evento(489, entra, p9, e1).
evento(517, sale, p9, e1).
evento(517, entra, p9, e2).
evento(547, sale, p9, e2).
evento(547, entra, p9, e3).
evento(588, sale, p9, e3).
evento(588, entra, p9, e4).
evento(622, sale, p9, e4).
evento(622, entra, p9, e5).
evento(651, sale, p9, e5).
evento(651, entra, p9, e6).
evento(688, sale, p9, e6).
evento(688, entra, p9, e7).
evento(714, sale, p9, e7).
% p10
evento(525, entra, p10, e1).
evento(553, sale, p10, e1).
evento(553, entra, p10, e2).
evento(598, sale, p10, e2).
evento(598, entra, p10, e3).
evento(625, sale, p10, e3).
evento(625, entra, p10, e4).
evento(659, sale, p10, e4).
evento(659, entra, p10, e5).
evento(688, sale, p10, e5).
evento(688, entra, p10, e6).
evento(725, sale, p10, e6).
evento(725, entra, p10, e7).
evento(751, sale, p10, e7).
% p11
evento(577, entra, p11, e1).
evento(605, sale, p11, e1).
evento(605, entra, p11, e2).
evento(635, sale, p11, e2).
evento(635, entra, p11, e3).
evento(662, sale, p11, e3).
evento(662, entra, p11, e4).
evento(696, sale, p11, e4).
evento(696, entra, p11, e5).
evento(725, sale, p11, e5).
evento(725, entra, p11, e6).
% p12
evento(614, entra, p12, e1).
evento(642, sale, p12, e1).
evento(642, entra, p12, e2).
evento(672, sale, p12, e2).
evento(672, entra, p12, e3).
evento(699, sale, p12, e3).
evento(699, entra, p12, e4).
% p13
evento(651, entra, p13, e1).
evento(679, sale, p13, e1).
evento(679, entra, p13, e2).
evento(709, sale, p13, e2).
evento(709, entra, p13, e3).
evento(736, sale, p13, e3).
% p14
evento(688, entra, p14, e1).
evento(716, sale, p14, e1).
evento(716, entra, p14, e2).
evento(746, sale, p14, e2).
evento(746, entra, p14, e3).
% p15
evento(716, entra, p15, e1).
evento(744, sale, p15, e1).
evento(744, entra, p15, e2).
% p16
evento(744, entra, p16, e1).
% p17
% p18
evento(700, entra, p18, e1).
evento(728, sale, p18, e1).
evento(729, entra, p18, e2).
evento(731, entra, p18, e5).
