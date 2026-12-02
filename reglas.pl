%% reglas.pl -- Reglas del gemelo digital de la linea de produccion (#32).
%% Todas las decisiones del dominio viven aqui (la interfaz solo consulta y muestra).
%% Convencion: T es el instante (segundos); ahora(T) es el instante por omision.
%% Las condiciones devuelven  si(Evidencia) | no | no_se_sabe(Razon).

:- dynamic peso/2.
:- use_module(library(lists)).
:- use_module(library(aggregate)).
:- use_module(library(apply)).

%% ---------- Decisiones del estudiante (UN SOLO LUGAR) ----------
umbral(cerca_de_relevar, 0.9).     % ciclo >= 90 % del limitante: puede relevarlo
umbral(variacion, 0.10).           % +-10 % de variacion normal del ciclo
umbral(discrepancia, 1).           % |reportado - real| >= 1 vuelve dudoso un contador
umbral(ciclos_sin_salida, 3).      % 3 ciclos sin salir contradicen "procesando"
peso(minuto_de_salida, 1).         % <<< LA PRIORIDAD DE ATENCION VIVE AQUI >>>
peso(pieza_en_riesgo, 5).          % una pieza en riesgo pesa como 5 minutos de salida

%% ---------- Utilidades ----------
takt(Takt) :- turno(Seg, Dem), Takt is Seg / Dem.
ultima_estacion(E) :- aggregate_all(max(O, X), estacion(X, O, _), max(_, E)).
orden(E, O) :- estacion(E, O, _).

modelo_en(T, M) :-
    findall(S-M0, (evento(S, cambio_modelo, planta, M0), S =< T), L),
    ( L == [] -> modelo_inicial(M) ; max_member(_-M, L) ).
ciclo_modelo(M, E, C) :-
    estacion(E, _, C0),
    ( ajuste_modelo(M, E, P) -> C is round(C0 * (100 + P)) / 100 ; C = C0 ).
ciclo_efectivo(T, E, C) :- modelo_en(T, M), ciclo_modelo(M, E, C).

ultimo(T, Ent, Var, Valor, Tm) :-
    aggregate_all(max(S, V), (lectura(Ent, Var, V, S), S =< T), max(Tm, Valor)).
estado_reportado(T, E, Est) :- ultimo(T, E, estado, Est, _).
nivel(T, B, N) :-                              % falla si no hay lectura o esta fuera de rango
    ultimo(T, B, nivel, N, _), rango(nivel_buffer, Mn, Mx), N >= Mn, N =< Mx.
nivel_o_desc(T, B, N) :- ( nivel(T, B, N0) -> N = N0 ; N = desconocido ).

paro_vigente(T, E, Causa, Ini) :-
    evento(Ini, paro, E, Causa), Ini =< T,
    \+ ( evento(R, reanuda, E, _), R > Ini, R =< T ).
ultima_salida(T, E, S) :- aggregate_all(max(S0), (evento(S0, sale, _, E), S0 =< T), S).

%% ---------- Condiciones de tres valores ----------
bloqueada(T, E, V) :-
    estado_reportado(T, E, Est),
    (   Est == bloqueada
    ->  (   buffer(B, E, _, Cap)
        ->  nivel_o_desc(T, B, N),
            (   N == desconocido -> V = no_se_sabe(buffer_sin_dato(B))
            ;   N =:= Cap        -> V = si(buffer_lleno(B, N, Cap))
            ;   V = no_se_sabe(dice_bloqueada_pero_buffer_no_lleno(B, N)) )
        ;   V = no_se_sabe(sin_buffer_de_salida) )
    ;   V = no ).
sin_piezas(T, E, V) :-
    estado_reportado(T, E, Est),
    (   Est == esperando
    ->  (   buffer(B, _, E, _)
        ->  nivel_o_desc(T, B, N),
            (   N == desconocido -> V = no_se_sabe(buffer_sin_dato(B))
            ;   N =:= 0          -> V = si(buffer_vacio(B))
            ;   V = no_se_sabe(dice_esperando_pero_buffer_con_piezas(B, N)) )
        ;   V = si(sin_material) )
    ;   V = no ).
trabajando(T, E, V) :-
    estado_reportado(T, E, Est),
    (   Est == procesando
    ->  (   paro_vigente(T, E, Causa, _)
        ->  V = no_se_sabe(dice_procesando_con_paro_vigente(Causa))
        ;   ultima_salida(T, E, S), Seg is T - S, ciclo_efectivo(T, E, C),
            umbral(ciclos_sin_salida, K), Seg > K * C
        ->  V = no_se_sabe(sin_salida_hace(Seg))
        ;   V = si(procesando) )
    ;   V = no ).

clase(T, E, Clase) :-                    % paro | bloqueada | inanicion | trabajando | desconocida(R)
    estado_reportado(T, E, Est),
    (   Est == falla -> Clase = paro
    ;   Est == bloqueada -> bloqueada(T, E, V), cv(V, bloqueada, Clase)
    ;   Est == esperando -> sin_piezas(T, E, V), cv(V, inanicion, Clase)
    ;   trabajando(T, E, V), cv(V, trabajando, Clase) ).
cv(si(_), C, C).
cv(no_se_sabe(R), _, desconocida(R)).

%% =====================================================================
%% SITUACION 1 -- El cuello de botella que se mudo
%% =====================================================================
limitante(T, R) :-
    findall(O-E, (estacion(E, O, _), clase(T, E, paro)), Ps),
    (   Ps \== []
    ->  msort(Ps, [_-E|_]),
        ( paro_vigente(T, E, Causa, Ini) -> true ; Causa = sin_dato, Ini = T ),
        R = limita(E, paro, [paro(E, Causa, Ini)])
    ;   findall(C-E, (estacion(E, _, _), clase(T, E, trabajando), ciclo_efectivo(T, E, C)), Tr),
        (   Tr == [] -> R = no_se_sabe(ninguna_estacion_trabajando)
        ;   max_member(Cmax-Emax, Tr),
            findall(E2-Rz, (estacion(E2, _, _), clase(T, E2, desconocida(Rz)),
                            ciclo_efectivo(T, E2, C2), C2 >= Cmax), Dud),
            (   Dud \== []
            ->  R = no_se_sabe(estaciones_dudosas_podrian_limitar(Dud))
            ;   modelo_en(T, M), estacion(Emax, _, Cnom),
                R = limita(Emax, ciclo, [ciclo(Cmax), ciclo_nominal(Cnom), modelo(M), la_mas_lenta_entre_las_que_trabajan]) ) ) ).

cerca_de_relevar(T, Lista) :-
    limitante(T, limita(L, ciclo, _)), ciclo_efectivo(T, L, CL), umbral(cerca_de_relevar, U),
    findall(E-C, (estacion(E, _, _), E \== L, clase(T, E, trabajando),
                  ciclo_efectivo(T, E, C), C >= U * CL), Lista), !.
cerca_de_relevar(_, []).

alcanza_takt(T, R) :-
    limitante(T, limita(L, ciclo, _)), ciclo_efectivo(T, L, C), takt(Tk),
    Cap is 3600 / C, Req is 3600 / Tk,
    ( Cap >= Req -> R = si(capacidad(Cap), requerida(Req)) ; R = no(capacidad(Cap), requerida(Req)) ), !.
alcanza_takt(T, R) :-
    limitante(T, limita(_, paro, _)) -> R = no_se_sabe(hay_un_paro_en_curso) ; R = no_se_sabe(sin_limitante).

%% Consulta inversa: que tendria que cambiar para que otra estacion limite / para llegar al takt
que_falta(T, Cambios) :-
    limitante(T, limita(L, ciclo, _)), ciclo_efectivo(T, L, CL), takt(Tk),
    findall(C-E, (estacion(E, _, _), E \== L, clase(T, E, trabajando), ciclo_efectivo(T, E, C)), Otras),
    (   Otras \== []
    ->  max_member(C2-E2, Otras), D is CL - C2,
        A = [para_que_limite(E2, bajar_ciclo_de(L, de(CL), a_menos_de(C2), restando(D)))]
    ;   A = [] ),
    (   CL > Tk -> B = [para_el_takt(bajar_ciclo_de(L, de(CL), a(Tk)))] ; B = [] ),
    append(A, B, Cambios), !.
que_falta(T, [el_paro_define_el_limite(E)]) :- limitante(T, limita(E, paro, _)), !.
que_falta(_, [no_se_sabe]).

%% Por que E no limita (pregunta "por que la 4 y no la 6")
por_que_no(T, E, Razones) :-
    limitante(T, limita(L, _, _)), E \== L,
    clase(T, E, Clase), ciclo_efectivo(T, E, C), estacion(E, _, Cnom),
    ( Clase = desconocida(_) -> R1 = [dato_dudoso(Clase)] ; R1 = [su_clase(Clase)] ),
    ciclo_efectivo(T, L, CL),
    ( C < CL -> R2 = [su_ciclo_efectivo_es_menor(E, C, L, CL)] ; R2 = [] ),
    ( Cnom > C -> R3 = [] ; Cnom < C -> modelo_en(T, M), R3 = [el_modelo_alargo_su_ciclo(Cnom, C, M)] ; R3 = [] ),
    ( estacion(L, _, CnomL), CnomL < Cnom -> R4 = [en_la_ficha_E_es_mas_lenta(Cnom, CnomL)] ; R4 = [] ),
    append([R1, R2, R3, R4], Razones).

%% =====================================================================
%% SITUACION 2 -- Tres minutos en la estacion 4 (cascada)
%% =====================================================================
cascada(paro(E, Ini, Dur), Items) :-
    Fin is Ini + Dur,
    arriba(E, Ini, Ini, Fin, A), abajo(E, Ini, Fin, Ini, D),
    append(A, D, L0),
    findall(S-I, (member(I, L0), tiempo_item(I, S)), Par), keysort(Par, Ord), pairs_values(Ord, Items).
tiempo_item(bloqueada(_, T, _), T).
tiempo_item(sin_piezas(_, T, _), T).
tiempo_item(absorbe(_, T), T).
tiempo_item(dato_dudoso(_), 1.0e12).

arriba(E, TS, Ini, Fin, Items) :-
    (   buffer(B, P, E, Cap)
    ->  (   nivel(Ini, B, N)
        ->  ciclo_efectivo(Ini, P, C), TB is TS + (Cap - N) * C,
            (   TB =< Fin
            ->  Items = [bloqueada(P, TB, buffer_lleno(B)) | R], arriba(P, TB, Ini, Fin, R)
            ;   Items = [absorbe(B, TB)] )
        ;   Items = [dato_dudoso(B)] )
    ;   Items = [] ).
abajo(E, TS, Fin, Ini, Items) :-
    (   buffer(B, E, S, _)
    ->  (   nivel(Ini, B, N)
        ->  ciclo_efectivo(Ini, S, C), TV is TS + N * C,
            (   TV =< Fin
            ->  Items = [sin_piezas(S, TV, buffer_vacio(B)) | R], abajo(S, TV, Fin, Ini, R)
            ;   Items = [absorbe(B, TV)] )
        ;   Items = [dato_dudoso(B)] )
    ;   Items = [] ).

perdida_salida(paro(E, Ini, Dur), Items, Seg) :-
    ultima_estacion(U), Fin is Ini + Dur,
    (   E == U -> Seg = Dur
    ;   member(sin_piezas(U, TS, _), Items) -> Seg is Fin - TS
    ;   Seg = 0 ).

duracion_para_llegar(paro(E, Ini, _), Obj, Dur) :-       % consulta inversa
    Grande is 1.0e9 + Ini, cascada(paro(E, Ini, Grande), Items),
    (   member(bloqueada(Obj, T, _), Items) ; member(sin_piezas(Obj, T, _), Items) ), !,
    Dur is ceiling(T - Ini).

ampliar_para_frenar(paro(E, Ini, Dur), ampliar(B, de(Cap), a(Nueva))) :-
    cascada(paro(E, Ini, Dur), Items), Fin is Ini + Dur,
    findall(O-bloqueada(P, TB, X), (member(bloqueada(P, TB, X), Items), orden(P, O)), Bs),
    Bs \== [], msort(Bs, [_-bloqueada(P, _, _)|_]),        % la mas lejana aguas arriba
    buffer(B, P, S, Cap), nivel(Ini, B, N), ciclo_efectivo(Ini, P, C),
    (   S == E -> TS = Ini ; member(bloqueada(S, TS, _), Items) ),
    Nueva is N + ceiling((Fin - TS) / C).

%% =====================================================================
%% SITUACION 3 -- Un tecnico, dos estaciones detenidas (dilema)
%% =====================================================================
paros_pendientes(T, Paros) :-
    findall(Ini-paro(E, Causa, Ini), paro_vigente(T, E, Causa, Ini), L),
    msort(L, S), pairs_values(S, Paros).

decide(Paros, Plan, Expl) :- ahora(T), decide(T, Paros, Plan, Expl).
decide(T, Paros, Plan, Expl) :-
    (   \+ tecnico(_, _) -> Plan = sin_plan, Expl = [motivo(no_hay_tecnico_disponible)]
    ;   Paros == [] -> Plan = sin_plan, Expl = [motivo(no_hay_paros_por_atender)]
    ;   tecnico(_, Ubic),
        findall(Costo-P, (permutation(Paros, Ord), plan(T, Ubic, Ord, P), P = plan(_, _, m(_, _, Costo, _))), L0),
        msort(L0, L1), pairs_values(L1, Planes),
        nth1(I, Planes, Plan),
        explicar(T, Planes, I, Expl) ).

plan(T, Ubic, Ord, plan(Ord, Pasos, m(Min, Escapan, Costo, FinTotal))) :-
    atender(Ubic, T, Ord, Pasos),
    last(Pasos, paso(_, _, FinTotal, _)),
    Min is (FinTotal - T) / 60,
    findall(N, ( member(paso(paro(X, calidad, _), _, _, _), Pasos),
                 llegada_a(Pasos, X, Ll), escapan(T, X, Ll, N) ), Ns),
    sum_list(Ns, Escapan),
    peso(minuto_de_salida, W1), peso(pieza_en_riesgo, W2),
    Costo is W1 * Min + W2 * Escapan.
atender(_, _, [], []).
atender(Pos, Tt, [paro(E, Causa, Ini)|R], [paso(paro(E, Causa, Ini), Llega, Fin, Casc)|Ps]) :-
    orden(Pos, O1), orden(E, O2), traslado_por_estacion(K),
    Llega is Tt + K * abs(O1 - O2), tiempo_reparacion(Causa, Rep), Fin is Llega + Rep,
    Dur is Fin - Ini, cascada(paro(E, Ini, Dur), Casc),
    atender(E, Fin, R, Ps).
llegada_a(Pasos, X, Ll) :- member(paso(paro(X, _, _), Ll, _, _), Pasos), !.

%% Piezas en riesgo: pasaron por la estacion de calidad despues del ultimo instante bueno.
en_riesgo(T, X, Lista) :-
    ultimo_ok(X, Tok),
    findall(S-P, (evento(S, sale, P, X), S > Tok, S =< T), L0), msort(L0, L), pairs_values(L, Lista).
salida_estimada(T, X, P, TS) :-
    ultima_estacion(U), ciclo_efectivo(T, U, CU),
    (   evento(S, sale, P, U), S =< T -> TS = S
    ;   findall(Sx-Q, (evento(Sx, sale, Q, X), Sx =< T, \+ (evento(S2, sale, Q, U), S2 =< T)), L0),
        msort(L0, L), pairs_values(L, Fila), nth1(K, Fila, P), TS is T + K * CU ).
escapan(T, X, Llega, N) :-
    en_riesgo(T, X, Lista),
    aggregate_all(count, (member(P, Lista), salida_estimada(T, X, P, TS), TS =< Llega), N).

explicar(T, Planes, I, Expl) :-
    nth1(I, Planes, plan(Ord, Pasos, m(Min, Esc, Costo, _))),
    peso(minuto_de_salida, W1), peso(pieza_en_riesgo, W2),
    orden_txt(Ord, OT),
    ( I =:= 1 -> Tit = "Plan recomendado" ; Tit = "Plan alternativo (no recomendado)" ),
    format(string(L1), "~s: se atiende ~w.", [Tit, OT]),
    format(string(L2), "Costo ~2f = ~2f min de salida x ~w + ~w piezas que escapan x ~w.", [Costo, Min, W1, Esc, W2]),
    Pasos = [_|Resto],
    findall(S, ( member(paso(paro(E, Ca, _), Ll, _, _), Resto), Espera is Ll - T,
                 format(string(S), "Se le falla a ~w (~w): espera ~w s hasta que llegue el tecnico.", [E, Ca, Espera]) ), Fallas),
    (   nth1(J, Planes, plan(Ord2, _, m(Min2, Esc2, Costo2, _))), J =\= I
    ->  orden_txt(Ord2, OT2),
        ( I =:= 1 -> Pre = "No se elige" ; Pre = "Es mejor" ),
        format(string(L4), "~s ~w: costaria ~2f (~2f min de salida y ~w piezas que escapan).", [Pre, OT2, Costo2, Min2, Esc2]),
        (   Esc =\= Esc2
        ->  Wb is W1 * (Min - Min2) / (Esc2 - Esc),
            format(string(L5), "Para invertir el orden: si una pieza en riesgo pesara menos de ~3f minutos de salida (hoy pesa ~w), el orden cambiaria.", [Wb, W2]),
            Extra = [L4, L5]
        ;   Extra = [L4] )
    ;   Extra = [] ),
    append([[L1, L2], Fallas, Extra], Expl).
orden_txt(Ord, T) :- findall(S, (member(paro(E, C, _), Ord), format(string(S), "~w (~w)", [E, C])), Ss),
                     atomic_list_concat(Ss, ' y luego ', A), atom_string(A, T).

%% =====================================================================
%% SITUACION 4 -- La pieza que estaba a medias
%% =====================================================================
kord(sale, 0). kord(entra, 1).
eventos_pieza(T, P, Es) :-
    findall(S-O-K-E, (evento(S, K, P, E), kord(K, O), S =< T), L), msort(L, Es0),
    findall(K-E, member(_-_-K-E, Es0), Es).
trayecto([], nada).
trayecto(Es, Fin) :- Es = [_|_], foldl(paso_t, Es, nada, Fin).
paso_t(_, invalida, invalida) :- !.
paso_t(entra-E, nada, dentro(E)) :- !, ( orden(E, 1) -> true ; fail ).
paso_t(entra-E2, fuera(E1), dentro(E2)) :- orden(E1, O), orden(E2, O2), O2 =:= O + 1, !.
paso_t(sale-E, dentro(E), fuera(E)) :- !.
paso_t(_, _, invalida).

ubicacion(T, P, U) :-
    (   evento(S, rechazo_calidad, _, P), S =< T -> U = retirada
    ;   eventos_pieza(T, P, Es),
        (   Es == [] -> ( lote(P) -> U = sin_entrar ; fail )
        ;   trayecto(Es, Fin),
            (   Fin == invalida -> findall(E, member(_-E, Es), Est0), sort(Est0, Est), U = discordante(Est)
            ;   Fin = dentro(E) -> U = en(E)
            ;   Fin = fuera(E) -> ( ultima_estacion(E) -> U = salio ; buffer(B, E, _, _), U = en(B) ) ) ) ).

real(T, E, entradas, N) :- aggregate_all(count, (lote(P), evento(S, entra, P, E), S =< T), N).
real(T, E, salidas, N)  :- aggregate_all(count, (lote(P), evento(S, sale, P, E), S =< T), N).
discrepancia(T, E, Var, Rep, Real) :-
    member(Var, [entradas, salidas]), ultimo(T, E, Var, Rep0, Tm), rango(contador, Mn, Mx),
    Rep0 >= Mn, Rep0 =< Mx, Rep = Rep0,
    real(Tm, E, Var, Real), umbral(discrepancia, U), abs(Rep - Real) >= U.
estacion_dudosa(T, E, Ds) :-
    estacion(E, _, _), findall(d(Var, Rep, Real), discrepancia(T, E, Var, Rep, Real), Ds), Ds \== [].
lugar_dudoso(T, L, Razon) :-
    (   estacion(L, _, _) -> estacion_dudosa(T, L, Ds), Razon = contador_discrepa(L, Ds)
    ;   buffer(L, O, D, _),
        findall(E-Ds, ( member(E, [O, D]), estacion_dudosa(T, E, Ds) ), Rs), Rs \== [],
        Razon = contadores_vecinos_discrepan(Rs) ).
cuenta_esperada(T, L, N) :- aggregate_all(count, (lote(P), ubicacion(T, P, en(L))), N).
conteo_fisico(T, L, N, S) :- aggregate_all(max(S0, N0), (evento(S0, conteo_fisico, L, N0), S0 =< T), max(S, N)).

veredicto_pieza(T, P, V) :-
    ubicacion(T, P, U),
    (   U == sin_entrar -> V = no_esta(no_ha_entrado_a_la_linea)
    ;   U == retirada -> V = no_esta(retirada_por_calidad)
    ;   U == salio -> V = no_esta(ya_salio_de_la_linea)
    ;   U = discordante(Es) -> V = no_se(trayectoria_imposible, conteo_fisico(Es))
    ;   U = en(L)
    ->  (   lugar_dudoso(T, L, Raz)
        ->  (   conteo_fisico(T, L, N, _)
            ->  cuenta_esperada(T, L, Exp),
                (   N =:= Exp -> V = esta(L, confirmada_por_conteo_fisico)
                ;   V = no_se(conteo_discrepa(contado(N), esperadas(Exp)), conteo_fisico(L)) )
            ;   V = no_se(Raz, conteo_fisico(L)) )
        ;   V = esta(L, sin_duda) ) ).

pieza_a_medias(T, P, E) :-
    lote(P), ubicacion(T, P, en(E)), estacion(E, _, _), eventos_pieza(T, P, Es), last(Es, entra-E),
    ( paro_vigente(T, E, _, _) ; estado_reportado(T, E, falla) ), !.

reanudar(T, E, Decision) :-
    findall(P-V, (pieza_a_medias(T, P, E), veredicto_pieza(T, P, V)), L),
    (   L == [] -> Decision = ya(sin_piezas_a_medias)
    ;   findall(C, member(_-no_se(_, C), L), Cs), Cs \== [] -> Decision = verificar_antes(Cs)
    ;   Decision = ya(piezas_a_medias_ubicadas(L)) ).

balance_global(T, R) :-
    (   ultimo(T, e1, entradas, _, _), ultima_estacion(U0), ultimo(T, U0, salidas, _, _)
    ->  balance_medido(T, R)
    ;   R = sin_contadores ).
balance_medido(T, R) :-
    ultimo(T, e1, entradas, Ent, _), ultima_estacion(U), ultimo(T, U, salidas, Sal, _),
    aggregate_all(count, (evento(S, rechazo_calidad, _, _), S =< T), Ret),
    Esperadas is Ent - Sal - Ret,
    aggregate_all(count, (lote(P), ubicacion(T, P, X), ( X = en(_) ; X = discordante(_) )), Vis),
    findall(E, estacion_dudosa(T, E, _), Dudosas),
    (   Esperadas =:= Vis, Dudosas == [] -> R = cuadra
    ;   Esperadas =:= Vis -> R = cuadra_pero_no_se_da_por_bueno(estaciones_con_discrepancias(Dudosas))
    ;   R = no_cuadra(esperadas(Esperadas), visibles(Vis)) ).

%% =====================================================================
%% SITUACION 5 -- El mismo tiempo, dos veredictos
%% =====================================================================
tiempo_esperado(P, E, S) :- evento(Tin, entra, P, E), modelo_en(Tin, M), ciclo_modelo(M, E, S).
duracion_pieza(P, E, D) :- evento(Ti, entra, P, E), evento(To, sale, P, E), To > Ti, D is To - Ti.
muestra(T, E, P, D, Esp) :-
    aggregate_all(max(To, P0), (evento(To, sale, P0, E), To =< T), max(_, P)),
    duracion_pieza(P, E, D), tiempo_esperado(P, E, Esp).

veredicto_tiempo(T, E, V) :-
    clase(T, E, Clase),
    (   Clase = desconocida(R) -> V = no_se_sabe(R)
    ;   Clase == paro -> V = anomala(estacion_en_paro)
    ;   ( Clase == bloqueada ; Clase == inanicion ) -> V = normal(espera(Clase))
    ;   muestra(T, E, P, D, Esp)
    ->  umbral(variacion, U), Alto is Esp * (1 + U), Bajo is Esp * (1 - U),
        (   D > Alto  -> V = anomala(lentitud_real(pieza(P), observado(D), esperado(Esp)))
        ;   D < Bajo  -> V = anomala(no_se_alargo(pieza(P), observado(D), esperado(Esp)))
        ;   V = normal(variacion_normal(pieza(P), observado(D), esperado(Esp))) )
    ;   V = no_se_sabe(sin_muestras) ).

%% =====================================================================
%% Contrato del gemelo: situacion/3 sobre estaciones, buffers y piezas
%% =====================================================================
situacion(E, cuello, Ev)            :- ahora(T), limitante(T, limita(E, R, X)), Ev = R-X.
situacion(E, cerca_de_relevar(C), Ev) :- ahora(T), cerca_de_relevar(T, L), member(E-C, L), Ev = ciclo(C).
situacion(E, bloqueada, Ev)         :- ahora(T), estacion(E, _, _), bloqueada(T, E, si(Ev)).
situacion(E, inanicion, Ev)         :- ahora(T), estacion(E, _, _), sin_piezas(T, E, si(Ev)).
situacion(E, en_paro, Ev)           :- ahora(T), estacion(E, _, _), paro_vigente(T, E, Ca, Ini), Ev = paro(Ca, Ini).
situacion(E, tiempo_anomalo, Ev)    :- ahora(T), estacion(E, _, _), veredicto_tiempo(T, E, anomala(Ev)).
situacion(E, no_se_sabe, Ev)        :- ahora(T), estacion(E, _, _), clase(T, E, desconocida(Ev)).
situacion(B, nivel_dudoso, Ev)      :- ahora(T), buffer(B, _, _, _), nivel_o_desc(T, B, desconocido), Ev = fuera_de_rango_o_sin_dato.
situacion(P, pieza_en_duda, Ev)     :- ahora(T), lote(P), veredicto_pieza(T, P, no_se(R, C)), Ev = R-C.

%% Las cinco preguntas de "por que no basta un script": mismas reglas, distintos argumentos
pregunta(1, T, limitante(R))  :- limitante(T, R).
pregunta(2, T, por_que_no(E, Rz)) :- limitante(T, limita(L, _, _)), orden(L, O), O2 is O + 1, ( orden(E, O2) ; O3 is O - 1, orden(E, O3) ), !, por_que_no(T, E, Rz).
pregunta(3, T, cascada(Items)) :- paros_pendientes(T, [paro(E, _, Ini)|_]), cascada(paro(E, Ini, 180), Items).
pregunta(4, T, hasta_e1(Dur)) :- paros_pendientes(T, [paro(E, _, Ini)|_]), duracion_para_llegar(paro(E, Ini, 180), e1, Dur).
pregunta(5, _, cascada(Items)) :- cascada(paro(e2, 700, 300), Items).
