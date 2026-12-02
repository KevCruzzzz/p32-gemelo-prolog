%% servidor.pl -- Servidor web del gemelo (SWI-Prolog). Solo expone consultas a las reglas.
%% Arrancar:  swipl servidor.pl [puerto]      (por omision 8081)
:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_parameters)).
:- use_module(library(http/http_files)).
:- use_module(library(lists)).
:- ['hechos', 'reglas'].
:- initialization(main, main).

:- dynamic base_dir/1.
:- prolog_load_context(directory, D), assertz(base_dir(D)).

:- http_handler(root(.),            index,        []).
:- http_handler(root(api/estado),   h_estado,     []).
:- http_handler(root(api/cascada),  h_cascada,    []).
:- http_handler(root(api/dilema),   h_dilema,     []).
:- http_handler(root(api/piezas),   h_piezas,     []).
:- http_handler(root(api/pregunta), h_pregunta,   []).

main(Argv) :-
    ( Argv = [P|_], atom_number(P, Port) -> true ; Port = 8081 ),
    http_server(http_dispatch, [port(Port)]),
    format("Gemelo digital en http://0.0.0.0:~w~n", [Port]),
    thread_get_message(_).

index(Req) :- base_dir(D), directory_file_path(D, 'web/index.html', F), http_reply_file(F, [unsafe(true)], Req).

param_t(Req, T) :- ahora(A), http_parameters(Req, [t(T, [integer, default(A)])]).
s(X, S) :- format(string(S), "~w", [X]).

%% ---------- /api/estado ----------
h_estado(Req) :-
    param_t(Req, T), takt(Tk), modelo_en(T, M),
    limitante(T, Lim), lim_dict(Lim, LD),
    ( cerca_de_relevar(T, Cerca0) -> true ; Cerca0 = [] ), findall(E, member(E-_, Cerca0), Cerca),
    ( Lim = limita(LE, _, _) -> true ; LE = none ),
    findall(_{id:E, orden:O, ciclo_nominal:Cn, ciclo_efectivo:Ce, reportado:Rep, clase:CT,
              limitante:Li, cerca:Cb, tiempo:TD},
            ( estacion(E, O, Cn), ciclo_efectivo(T, E, Ce), estado_reportado(T, E, Rep),
              clase(T, E, Cl), clase_txt(Cl, CT), ( E == LE -> Li = true ; Li = false ), ( memberchk(E, Cerca) -> Cb = true ; Cb = false ),
              veredicto_tiempo(T, E, V), vt_dict(V, TD) ),
            Es),
    findall(_{id:B, origen:O, destino:D, nivel:N, capacidad:Cap, dudoso:Du},
            ( buffer(B, O, D, Cap), nivel_o_desc(T, B, N0), ( N0 == desconocido -> N = null, Du = true ; N = N0, Du = false ) ),
            Bs),
    ( alcanza_takt(T, A) -> at_dict(A, AD) ; AD = _{ok:null, frase:"No se sabe."} ),
    ( que_falta(T, QF0) -> maplist(cambio_txt, QF0, QF) ; QF = [] ),
    ( Lim = limita(E1, ciclo, _), por_que_otra(T, E1, PQ) -> true ; PQ = [] ),
    reply_json_dict(_{t:T, takt:Tk, modelo:M, limitante:LD, estaciones:Es, buffers:Bs,
                      alcanza_takt:AD, que_falta:QF, por_que:PQ}).

por_que_otra(T, E1, Lista) :-             % "por que no la de ciclo nominal mas largo"
    aggregate_all(max(C, E), estacion(E, _, C), max(_, EM)),
    ( EM \== E1 -> por_que_no(T, EM, Rz), maplist(razon_txt, Rz, Fs),
                   format(string(Tit), "Por que ~w y no ~w:", [E1, EM]), Lista = [Tit|Fs]
    ; Lista = [] ).

lim_dict(limita(E, paro, Ev), _{estado:"limita", estacion:E, razon:"paro", frases:[F]}) :-
    Ev = [paro(E, Ca, Ini)], format(string(F), "~w esta detenida por ~w desde el segundo ~w: el paro manda.", [E, Ca, Ini]).
lim_dict(limita(E, ciclo, [ciclo(C), ciclo_nominal(Cn), modelo(M), _]),
         _{estado:"limita", estacion:E, razon:"ciclo", frases:[F1, F2]}) :-
    format(string(F1), "~w limita: su ciclo efectivo es ~w s, el mas largo entre las estaciones que trabajan.", [E, C]),
    format(string(F2), "Ciclo nominal ~w s, modelo vigente ~w.", [Cn, M]).
lim_dict(no_se_sabe(R), _{estado:"no_se_sabe", estacion:null, razon:Rz, frases:[F]}) :-
    s(R, Rz), format(string(F), "No se sabe: ~w", [R]).

clase_txt(desconocida(R), S) :- !, format(string(S), "no se sabe (~w)", [R]).
clase_txt(C, S) :- s(C, S).
vt_dict(normal(R), _{veredicto:"normal", frase:F}) :- razon_txt(R, F).
vt_dict(anomala(R), _{veredicto:"anomala", frase:F}) :- razon_txt(R, F).
vt_dict(no_se_sabe(R), _{veredicto:"no_se_sabe", frase:F}) :- razon_txt(R, F).
at_dict(si(capacidad(C), requerida(R)), _{ok:true, frase:F}) :-
    format(string(F), "Si alcanza el takt: ~1f piezas/h contra ~0f requeridas.", [C, R]).
at_dict(no(capacidad(C), requerida(R)), _{ok:false, frase:F}) :-
    format(string(F), "No alcanza el takt: ~1f piezas/h contra ~0f requeridas.", [C, R]).
at_dict(no_se_sabe(R), _{ok:null, frase:F}) :- format(string(F), "No se sabe: ~w", [R]).

cambio_txt(X, S) :- once(cambio_txt_(X, S)).
cambio_txt_(para_que_limite(E2, bajar_ciclo_de(L, de(C), a_menos_de(C2), restando(D))), S) :-
    format(string(S), "Para que limite ~w: bajar el ciclo de ~w de ~w s a menos de ~w s (-~1f s).", [E2, L, C, C2, D]).
cambio_txt_(para_el_takt(bajar_ciclo_de(L, de(C), a(Tk))), S) :-
    format(string(S), "Para alcanzar el takt: bajar el ciclo de ~w de ~w s a ~w s o menos.", [L, C, Tk]).
cambio_txt_(el_paro_define_el_limite(E), S) :- format(string(S), "El paro de ~w define el limite: hay que repararlo.", [E]).
cambio_txt_(X, S) :- s(X, S).

razon_txt(R, S) :- once(razon_txt_(R, S)).
razon_txt_(variacion_normal(pieza(P), observado(D), esperado(E)), S) :-
    format(string(S), "Normal: ~w tardo ~w s y se esperaban ~w s (dentro de la variacion).", [P, D, E]).
razon_txt_(lentitud_real(pieza(P), observado(D), esperado(E)), S) :-
    format(string(S), "Anomala, lentitud real: ~w tardo ~w s y se esperaban ~w s.", [P, D, E]).
razon_txt_(no_se_alargo(pieza(P), observado(D), esperado(E)), S) :-
    format(string(S), "Anomala: ~w tardo ~w s pero con el modelo vigente debia tardar ~w s; quiza se salto una operacion.", [P, D, E]).
razon_txt_(espera(C), S) :- format(string(S), "Normal: esta ~w, el tiempo largo es espera y no lentitud.", [C]).
razon_txt_(dice_procesando_con_paro_vigente(C), S) :-
    format(string(S), "No se sabe: reporta procesando pero hay un paro vigente (~w).", [C]).
razon_txt_(sin_salida_hace(X), S) :- format(string(S), "No se sabe: reporta procesando pero lleva ~w s sin salida.", [X]).
razon_txt_(sin_muestras, "No se sabe: no hay piezas medidas.").
razon_txt_(estacion_en_paro, "En paro.").
razon_txt_(su_clase(C), S) :- format(string(S), "Esta en estado ~w.", [C]).
razon_txt_(su_ciclo_efectivo_es_menor(E, C, L, CL), S) :-
    format(string(S), "El ciclo efectivo de ~w (~w s) es menor que el de ~w (~w s).", [E, C, L, CL]).
razon_txt_(el_modelo_alargo_su_ciclo(N, C, M), S) :-
    format(string(S), "El modelo ~w alargo su ciclo de ~w a ~w s.", [M, N, C]).
razon_txt_(en_la_ficha_E_es_mas_lenta(Cn, Cl), S) :-
    format(string(S), "En la ficha parece la mas lenta (~w s contra ~w s), pero la ficha no manda: manda el ciclo efectivo.", [Cn, Cl]).
razon_txt_(dato_dudoso(C), S) :- format(string(S), "Dato dudoso: ~w", [C]).
razon_txt_(contador_discrepa(E, [d(V, Rep, Real)|_]), S) :-
    format(string(S), "el contador de ~w de ~w dice ~w y los eventos suman ~w", [V, E, Rep, Real]).
razon_txt_(contadores_vecinos_discrepan(L), S) :-
    findall(F, (member(E-[d(V, Rep, Real)|_], L), format(string(F), "~w de ~w: dice ~w, eventos ~w", [V, E, Rep, Real])), Fs),
    atomic_list_concat(Fs, '; ', A), format(string(S), "contadores vecinos discrepan (~w)", [A]).
razon_txt_(trayectoria_imposible, "la trayectoria de la pieza es imposible (salta estaciones o aparece en dos a la vez)").
razon_txt_(conteo_discrepa(contado(N), esperadas(E)), S) :- format(string(S), "el conteo fisico conto ~w y los eventos esperaban ~w", [N, E]).
razon_txt_(R, S) :- s(R, S).

%% ---------- /api/cascada ----------
h_cascada(Req) :-
    http_parameters(Req, [estacion(E, [atom, default(e4)]), inicio(Ini, [integer, default(700)]),
                          duracion(Dur, [integer, default(180)])]),
    Paro = paro(E, Ini, Dur), cascada(Paro, Items), perdida_salida(Paro, Items, Perd),
    maplist(item_dict, Items, Ds),
    ( duracion_para_llegar(Paro, e1, D1) -> true ; D1 = null ),
    ( ampliar_para_frenar(Paro, ampliar(B, de(C0), a(C1))) -> Am = _{buffer:B, de:C0, a:C1} ; Am = null ),
    ( member(sin_piezas(e8, _, _), Items) -> Sal = "La salida de la linea se detiene." ; Perd =:= 0 -> Sal = "La salida no se detiene: los buffers absorben el paro." ; Sal = "La salida baja." ),
    reply_json_dict(_{paro:_{estacion:E, inicio:Ini, duracion:Dur}, items:Ds, perdida_salida_s:Perd,
                      efecto_en_salida:Sal, duracion_para_llegar_a_e1:D1, ampliar:Am}).
item_dict(I, _{tipo:Tp, entidad:En, segundo:Sg, frase:F}) :- item_f(I, Tp, En, Sg, F).
item_f(bloqueada(E, T, _), bloqueada, E, T, F) :- format(string(F), "~w se bloquea a los ~0f s: su buffer de salida se llena.", [E, T]).
item_f(sin_piezas(E, T, _), sin_piezas, E, T, F) :- format(string(F), "~w se queda sin piezas a los ~0f s: su buffer de entrada se vacia.", [E, T]).
item_f(absorbe(B, T), absorbe, B, T, F) :- format(string(F), "El buffer ~w absorbe el paro: tardaria hasta los ~0f s, despues de que termina.", [B, T]).
item_f(dato_dudoso(B), dato_dudoso, B, null, F) :- format(string(F), "No se sabe: el nivel de ~w es dudoso.", [B]).

%% ---------- /api/dilema ----------
h_dilema(Req) :-
    param_t(Req, T), paros_pendientes(T, Ps),
    maplist(paro_dict, Ps, PD),
    findall(P, decide(T, Ps, P, _), Planes),
    (   Planes = [sin_plan|_] -> decide(T, Ps, sin_plan, Ex), maplist(ex_txt, Ex, Exs),
        reply_json_dict(_{t:T, paros:PD, sin_plan:true, explicacion:Exs})
    ;   findall(_{recomendado:Rec, orden:Ord, costo:C, minutos_salida:Min, piezas_escapan:Esc, pasos:Pasos, explicacion:Ex},
                ( nth1(I, Planes, plan(O, Pa, m(Min, Esc, C, _))), ( I =:= 1 -> Rec = true ; Rec = false ),
                  findall(E, member(paro(E, _, _), O), Ord),
                  findall(_{estacion:E, causa:Ca, llega:Ll, termina:Fin},
                          member(paso(paro(E, Ca, _), Ll, Fin, _), Pa), Pasos),
                  explicar(T, Planes, I, Ex) ),
                Ds),
        reply_json_dict(_{t:T, paros:PD, sin_plan:false, planes:Ds})
    ).
paro_dict(paro(E, C, I), _{estacion:E, causa:C, desde:I}).
ex_txt(motivo(M), S) :- format(string(S), "No hay plan: ~w", [M]).

%% ---------- /api/piezas ----------
h_piezas(Req) :-
    param_t(Req, T), balance_global(T, B), bal_txt(B, BT),
    findall(_{pieza:P, veredicto:V, frase:F, conteo:C, a_medias:AM},
            ( lote(P), veredicto_pieza(T, P, Ve), ve_dict(Ve, V, F, C), ( pieza_a_medias(T, P, _) -> AM = true ; AM = false ) ),
            Ps),
    findall(E, ( estacion_dudosa(T, E, Ds), Ds \== [] ), Dud),
    reply_json_dict(_{t:T, balance:BT, estaciones_dudosas:Dud, piezas:Ps}).
ve_dict(Ve, V, F, C) :- once(ve_dict_(Ve, V, F, C)).
ve_dict_(esta(L, sin_duda), esta, F, null) :- format(string(F), "Esta en ~w.", [L]).
ve_dict_(esta(L, _), esta, F, null) :- format(string(F), "Esta en ~w (confirmada por conteo fisico).", [L]).
ve_dict_(no_esta(R), no_esta, F, null) :- ne_txt(R, X), format(string(F), "No esta: ~w.", [X]).
ve_dict_(no_se(R, conteo_fisico(L)), no_se, F, C) :-
    razon_txt(R, X), format(string(F), "No se sabe: ~w.", [X]),
    ( is_list(L) -> atomic_list_concat(L, ', ', LA) ; LA = L ),
    format(string(C), "Un conteo fisico en ~w lo resolveria.", [LA]).
ne_txt(no_ha_entrado_a_la_linea, "todavia no ha entrado a la linea").
ne_txt(retirada_por_calidad, "fue retirada por calidad").
ne_txt(ya_salio_de_la_linea, "ya salio de la linea").
bal_txt(sin_contadores, "Todavia no hay contadores medidos en este momento.").
bal_txt(cuadra, "El balance entradas - salidas cuadra y no hay discrepancias.").
bal_txt(cuadra_pero_no_se_da_por_bueno(estaciones_con_discrepancias(L)), S) :-
    atomic_list_concat(L, ', ', A),
    format(string(S), "El balance global cuadra, pero hay contadores que no coinciden (~w): un faltante y un sobrante se compensan, no se da por bueno.", [A]).
bal_txt(no_cuadra(esperadas(E), visibles(V)), S) :- format(string(S), "No cuadra: se esperaban ~w en linea y se ven ~w.", [E, V]).

%% ---------- /api/pregunta ----------
h_pregunta(Req) :-
    param_t(Req, T), http_parameters(Req, [n(N, [integer, default(1)])]),
    ( pregunta(N, T, R) -> resp_txt(R, Fs) ; Fs = ["No se sabe."] ),
    pregunta_txt(N, Q),
    reply_json_dict(_{n:N, pregunta:Q, respuesta:Fs}).
resp_txt(limitante(R), Fs) :- lim_dict(R, D), Fs = D.frases.
resp_txt(por_que_no(E, Rz), [Tit|Fs]) :- format(string(Tit), "Por que no ~w:", [E]), maplist(razon_txt, Rz, Fs).
resp_txt(cascada(Is), Fs) :- maplist(item_dict, Is, Ds), findall(F, member(_{frase:F, tipo:_, entidad:_, segundo:_}, Ds), Fs).
resp_txt(hasta_e1(D), [F]) :- format(string(F), "Un paro de ~w s o mas llega hasta la estacion 1.", [D]).
pregunta_txt(1, "Que estacion limita a la linea ahora?").
pregunta_txt(2, "Por que esa estacion y no una vecina?").
pregunta_txt(3, "Que estaciones se bloquean o se quedan sin piezas con el primer paro pendiente?").
pregunta_txt(4, "Que duracion de paro llegaria a la estacion 1?").
pregunta_txt(5, "Que pasa si un paro de 5 minutos fuera en la estacion 2?").
