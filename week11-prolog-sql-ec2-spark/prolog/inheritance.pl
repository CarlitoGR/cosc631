% inheritance.pl -- class hierarchy with property inheritance and override.
% The nearest class that defines an attribute wins (same rule as OO method lookup).
% Run: swipl -q -g main -t halt prolog/inheritance.pl

% is_a(Subclass, Superclass)
is_a(wheeled_vehicle, vehicle).
is_a(tracked_vehicle, vehicle).
is_a(truck,           wheeled_vehicle).
is_a(hmmwv,           wheeled_vehicle).
is_a(fuel_truck,      truck).
is_a(cargo_truck,     truck).
is_a(m1_abrams,       tracked_vehicle).

% prop(Class, Attribute, Value)
prop(vehicle,         armored,    no).
prop(vehicle,         crew,       1).
prop(wheeled_vehicle, wheels,     4).
prop(tracked_vehicle, wheels,     0).
prop(tracked_vehicle, armored,    yes).
prop(truck,           wheels,     6).
prop(truck,           crew,       2).
prop(truck,           payload_lb, 22000).
prop(hmmwv,           armored,    yes).
prop(fuel_truck,      payload_lb, 20000).
prop(fuel_truck,      cargo,      fuel).
prop(cargo_truck,     cargo,      general).
prop(m1_abrams,       crew,       4).

% instance(Object, Class)
instance(hmmwv_01, hmmwv).
instance(fuel_07,  fuel_truck).
instance(cargo_12, cargo_truck).
instance(tank_03,  m1_abrams).

% Transitive closure -- same shape as ancestor/2.
subclass_of(C, P) :- is_a(C, P).
subclass_of(C, P) :- is_a(C, M), subclass_of(M, P).

% lineage(Class, Ancestor, Depth): Class itself at depth 0, then upward.
lineage(C, C, 0).
lineage(C, A, D) :- is_a(C, P), lineage(P, A, D0), D is D0 + 1.

% Inherited lookup: first (nearest) class in the lineage that defines Attr.
value(Obj, Attr, Val) :-
    instance(Obj, C),
    attribute_of(Obj, Attr),
    once(( lineage(C, A, _), prop(A, Attr, Val) )).

attribute_of(Obj, Attr) :-
    instance(Obj, C),
    setof(At, A^D^V^(lineage(C, A, D), prop(A, At, V)), Attrs),
    member(Attr, Attrs).

main :-
    format("=== inheritance.pl ===~n"),
    setof(C-P, subclass_of(C, P), Pairs),
    format("subclass_of (closure): ~w~n~n", [Pairs]),
    format("~w~t~12|~w~t~26|~w~n", [obj, attr, val]),
    forall(( setof(O-A, attribute_of(O, A), OAs), member(O-A, OAs), value(O, A, V) ),
           format("~w~t~12|~w~t~26|~w~n", [O, A, V])).
