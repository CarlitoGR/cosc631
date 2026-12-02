% family.pl -- Brass, Prolog Tutorial ch. 1: facts, rules (views), joins, disjunction, recursion.
% Run: swipl -q -g main -t halt prolog/family.pl

:- discontiguous person/3, parent/2.

% person(Name, BirthYear, Sex) -- a relation; columns are identified by position.
person(eric,  1950, m).
person(mary,  1952, f).
person(alan,  1975, m).
person(susan, 1978, f).
person(kate,  1977, f).
person(tom,   2002, m).
person(lisa,  2005, f).

% parent(Parent, Child)
parent(eric, alan).
parent(mary, alan).
parent(eric, susan).
parent(mary, susan).
parent(alan, tom).
parent(kate, tom).
parent(alan, lisa).
parent(kate, lisa).

% couple(A, B) -- stored once; married_with/2 makes it symmetric.
couple(eric, mary).
couple(alan, kate).

% ---- Derived predicates (the Prolog equivalent of SQL views) ----
man(X)   :- person(X, _, m).
woman(X) :- person(X, _, f).

father(F, C) :- parent(F, C), man(F).
mother(M, C) :- parent(M, C), woman(M).

% Join through a shared variable P.
grandparent(G, C) :- parent(G, P), parent(P, C).

sibling(X, Y) :- parent(P, X), parent(P, Y), X \== Y.

% Disjunction: two rules with the same head.
% NOTE: married_with(X, Y) :- married_with(Y, X). loops forever under depth-first search.
married_with(X, Y) :- couple(X, Y).
married_with(X, Y) :- couple(Y, X).

% Recursion: transitive closure of parent/2.
ancestor(A, D) :- parent(A, D).
ancestor(A, D) :- parent(A, X), ancestor(X, D).

% Comparison after the variables are bound.
born_before(X, Year) :- person(X, Born, _), Born < Year.

% ---- Driver ----
show(Label, Template, Goal) :-
    (   setof(Template, Goal, Rows) -> true ; Rows = [] ),
    format("~w~t~32|~w~n", [Label, Rows]).

main :-
    format("=== family.pl ===~n"),
    show('men',                       X, man(X)),
    show('women',                     X, woman(X)),
    show('father(F,C)',               F-C, father(F, C)),
    show('mother(M,C)',               M-C, mother(M, C)),
    show('grandparent(G,C)',          G-C, grandparent(G, C)),
    show('sibling(X,Y)',              X-Y, sibling(X, Y)),
    show('married_with(X,Y)',         X-Y, married_with(X, Y)),
    show('ancestor(A,lisa)',          A, ancestor(A, lisa)),
    show('descendants of eric',       D, ancestor(eric, D)),
    show('born before 1976',          X, born_before(X, 1976)),
    show('grandchildren of mary',     C, grandparent(mary, C)).
