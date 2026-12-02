%% Pruebas plunit del gemelo.  Ejecutar desde la raiz del proyecto:
%%   swipl -g run_tests -t halt tests/reglas_tests.pl
:- use_module(library(plunit)).
:- ['../hechos', '../reglas'].

%% ---- Situacion 1: el cuello de botella que se mudo ----
:- begin_tests(s1_cuello).
test(el_cuello_se_muda_con_el_cambio_de_modelo) :-
    limitante(300, limita(E1, ciclo, _)), E1 == e4,          % antes del cambio manda la 4 (34 s)
    limitante(620, limita(E2, ciclo, _)), E2 == e6.          % despues, la 6 pasa de 31 a 37.2 s
test(estacion_de_ciclo_largo_pero_bloqueada_no_se_senala) :-
    limitante(420, limita(E, _, _)), E \== e4,               % la 4 tiene el ciclo mas largo, pero esta bloqueada
    clase(420, e4, bloqueada).
test(cerca_de_relevar_y_takt) :-
    cerca_de_relevar(620, L), memberchk(e4-34, L),
    alcanza_takt(620, no(capacidad(Cap), requerida(120))), Cap < 120.
test(consulta_inversa_que_falta) :-
    que_falta(620, Cs), memberchk(para_que_limite(e4, _), Cs), memberchk(para_el_takt(_), Cs).
test(por_que_la_4_y_no_la_6) :-
    por_que_no(620, e4, Rs), memberchk(su_ciclo_efectivo_es_menor(e4, 34, e6, _), Rs).
:- end_tests(s1_cuello).

%% ---- Situacion 2: tres minutos en la estacion 4 ----
:- begin_tests(s2_cascada).
test(cascada_en_orden_y_con_motivo) :-
    cascada(paro(e4, 700, 180), Is),
    memberchk(bloqueada(e3, 754, buffer_lleno(b3)), Is),
    memberchk(sin_piezas(e5, 758, buffer_vacio(b4)), Is),
    memberchk(bloqueada(e2, 874, _), Is).
test(los_buffers_absorben_y_la_cascada_se_detiene) :-
    cascada(paro(e4, 700, 180), Is),
    memberchk(absorbe(b1, _), Is), memberchk(absorbe(b5, _), Is),
    \+ memberchk(bloqueada(e1, _, _), Is),
    perdida_salida(paro(e4, 700, 180), Is, 0).
test(mismo_paro_en_el_cuello_cuesta_mas_a_la_salida) :-
    cascada(paro(e4, 700, 300), I4), perdida_salida(paro(e4, 700, 300), I4, P4),
    cascada(paro(e6, 700, 300), I6), perdida_salida(paro(e6, 700, 300), I6, P6),
    P6 > P4.
test(hipotesis_paro_de_5_minutos_en_la_2) :-
    cascada(paro(e2, 700, 300), Is), memberchk(bloqueada(e1, 784, _), Is),
    memberchk(sin_piezas(e3, 727, _), Is).
test(pregunta_al_reves) :-
    duracion_para_llegar(paro(e4, 700, 180), e1, 258),
    ampliar_para_frenar(paro(e4, 700, 180), ampliar(b2, de(5), a(6))), !.
:- end_tests(s2_cascada).

%% ---- Situacion 3: un tecnico, dos estaciones detenidas ----
:- begin_tests(s3_dilema).
test(orden_elegido_nombra_a_quien_se_le_falla) :-
    paros_pendientes(760, Ps), length(Ps, 2),
    decide(760, Ps, plan([paro(Primero, _, _)|_], _, _), Expl), !,
    Primero == e6,                                           % calidad primero: salen menos piezas en riesgo
    ( member(S, Expl), sub_string(S, _, _, _, "Se le falla a e4") -> true ).
test(hay_mas_planes_al_pedir_mas_soluciones) :-
    paros_pendientes(760, Ps), findall(P, decide(760, Ps, P, _), L), length(L, 2).
test(cambiar_la_prioridad_en_un_solo_lugar_invierte_el_orden,
     [setup(user:retract(peso(pieza_en_riesgo, 5))), cleanup((user:retractall(peso(pieza_en_riesgo, _)), user:assertz(peso(pieza_en_riesgo, 5))))]) :-
    user:assertz(peso(pieza_en_riesgo, 0.05)),
    paros_pendientes(760, Ps), decide(760, Ps, plan([paro(Primero, _, _)|_], _, _), _), !,
    Primero == e4.                                           % si la pieza pesa poco, manda el cuello
test(sin_tecnico_lo_dice_con_el_motivo,
     [setup(user:retract(tecnico(t1, e2))), cleanup(user:assertz(tecnico(t1, e2)))]) :-
    paros_pendientes(760, Ps), decide(760, Ps, sin_plan, [motivo(no_hay_tecnico_disponible)]).
:- end_tests(s3_dilema).

%% ---- Situacion 4: la pieza que estaba a medias ----
:- begin_tests(s4_piezas).
test(tres_respuestas_esta_no_esta_no_se_sabe) :-
    veredicto_pieza(760, p5, esta(e8, _)),
    veredicto_pieza(760, p17, no_esta(no_ha_entrado_a_la_linea)),
    veredicto_pieza(760, p11, no_esta(retirada_por_calidad)),
    veredicto_pieza(760, p13, no_se(_, conteo_fisico(b3))),
    veredicto_pieza(760, p18, no_se(trayectoria_imposible, _)).
test(un_faltante_y_un_sobrante_que_se_compensan_no_se_dan_por_buenos) :-
    balance_global(760, cuadra_pero_no_se_da_por_bueno(estaciones_con_discrepancias(L))),
    msort(L, [e3, e4]).
test(un_conteo_fisico_tardio_cambia_el_veredicto_con_las_mismas_reglas,
     [cleanup(user:retractall(evento(756, conteo_fisico, _, _)))]) :-
    veredicto_pieza(760, p13, no_se(_, _)),
    user:assertz(evento(756, conteo_fisico, b3, 1)),             % llega tarde: ya habia 1 pieza en b3
    veredicto_pieza(760, p13, esta(b3, confirmada_por_conteo_fisico)).
test(sin_contadores_no_rompe_el_balance) :-
    balance_global(620, sin_contadores).
test(un_conteo_que_no_cuadra_sigue_siendo_duda,
     [cleanup(user:retractall(evento(756, conteo_fisico, _, _)))]) :-
    user:assertz(evento(756, conteo_fisico, b3, 2)),
    veredicto_pieza(760, p13, no_se(conteo_discrepa(contado(2), esperadas(1)), _)).
test(reanudar_verifica_antes_y_ya_despues_del_conteo,
     [cleanup(user:retractall(evento(757, conteo_fisico, _, _)))]) :-
    reanudar(760, e4, verificar_antes([conteo_fisico(e4)])),
    user:assertz(evento(757, conteo_fisico, e4, 1)),
    reanudar(760, e4, ya(_)).
:- end_tests(s4_piezas).

%% ---- Situacion 5: el mismo tiempo, dos veredictos ----
:- begin_tests(s5_tiempo).
test(el_tiempo_esperado_depende_del_modelo_con_que_entro) :-
    tiempo_esperado(p4, e6, 31),                             % entro a las 472, antes del cambio (500)
    tiempo_esperado(p7, e6, E), abs(E - 37.2) < 1.0e-9, !.      % entro a las 581, ya con el modelo m2
test(la_misma_duracion_es_normal_en_un_modelo_y_anomala_en_otro) :-
    duracion_pieza(p4, e6, 33), duracion_pieza(p7, e6, 33),
    umbral(variacion, U),
    E4 is 31 * (1 + U), 33 =< E4,                            % normal con m1
    veredicto_tiempo(620, e6, anomala(no_se_alargo(pieza(p7), _, _))), !.   % anomala con m2
test(lentitud_real_y_espera_por_bloqueo_se_distinguen) :-
    veredicto_tiempo(620, e2, anomala(lentitud_real(_, observado(45), _))),
    veredicto_tiempo(620, e3, normal(espera(bloqueada))).
test(procesando_contradicho_da_no_se_sabe) :-
    veredicto_tiempo(620, e8, no_se_sabe(dice_procesando_con_paro_vigente(falta_material))).
test(lectura_fuera_de_rango_no_genera_alertas_ni_paros,
     [setup(user:retractall(ahora(_))), cleanup((user:retractall(ahora(_)), user:assertz(ahora(760))))]) :-
    user:assertz(ahora(620)),
    nivel_o_desc(620, b7, desconocido),
    situacion(b7, nivel_dudoso, _),
    paros_pendientes(620, Ps), \+ ( member(paro(b7, _, _), Ps) ),
    \+ situacion(_, bloqueada, buffer_lleno(b7, _, _)), !.
:- end_tests(s5_tiempo).

%% ---- Contrato y las cinco preguntas ----
:- begin_tests(contrato).
test(situacion_sobre_el_ahora) :-
    findall(E, situacion(E, en_paro, _), Es), msort(Es, [e4, e6]),
    situacion(e3, cuello, _) -> fail ; true.
test(las_cinco_preguntas_son_consultas_sobre_las_mismas_reglas) :-
    forall(member(N, [1, 2, 3, 4, 5]), ( pregunta(N, 620, _) -> true ; N >= 3 )),
    pregunta(1, 620, limitante(limita(e6, _, _))),
    pregunta(5, 760, cascada(_)).
:- end_tests(contrato).
