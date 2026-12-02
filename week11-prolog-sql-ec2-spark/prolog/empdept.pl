% empdept.pl -- the EMP/DEPT exercises (Q1-Q5) answered with Prolog rules.
% Facts come from empdept_facts.pl, GENERATED from sql/empdept.sql by sql_to_prolog.py.
% Run: swipl -q -g main -t halt prolog/empdept.pl

% Resolved relative to this file's directory.
:- ensure_loaded(empdept_facts).

% emp(Empno, Ename, Job, Mgr, Hiredate, Sal, Comm, Deptno)
% dept(Deptno, Dname, Loc)

% Q1: Which department is located in Boston?
q1(Deptno, Dname) :- dept(Deptno, Dname, 'BOSTON').

% Q2: Employees who work in RESEARCH (join on the shared variable D).
q2(Empno, Ename) :- dept(D, 'RESEARCH', _), emp(Empno, Ename, _, _, _, _, _, D).

% Q3: Employees who are a manager or the president (disjunction = two rules).
q3(Ename) :- emp(_, Ename, 'MANAGER',   _, _, _, _, _).
q3(Ename) :- emp(_, Ename, 'PRESIDENT', _, _, _, _, _).

% Q4: Employees who earn more than their direct supervisor.
% The comparison must follow both emp/8 literals, or Sal/MSal are unbound.
q4(Ename, Sal, Mname, MSal) :-
    emp(_, Ename, _, Mgr, _, Sal, _, _),
    emp(Mgr, Mname, _, _, _, MSal, _, _),
    Sal > MSal.

% Q5: Everyone managed directly or indirectly by JONES (recursion).
manages(Boss, E) :- emp(E, _, _, Boss, _, _, _, _).
manages(Boss, E) :- emp(X, _, _, Boss, _, _, _, _), manages(X, E).

% Same closure, tagged with the level (round of the fixpoint where it appears).
level(Boss, E, 1) :- emp(E, _, _, Boss, _, _, _, _).
level(Boss, E, L) :- emp(X, _, _, Boss, _, _, _, _), level(X, E, L0), L is L0 + 1.

q5(Ename, Level) :-
    emp(J, 'JONES', _, _, _, _, _, _),
    level(J, E, Level),
    emp(E, Ename, _, _, _, _, _, _).

main :-
    format("=== empdept.pl ===~n"),
    findall(D-N, q1(D, N), R1),            format("Q1 dept in BOSTON:            ~w~n", [R1]),
    setof(E-N, q2(E, N), R2),              format("Q2 employees in RESEARCH:     ~w~n", [R2]),
    setof(N, q3(N), R3),                   format("Q3 manager or president:      ~w~n", [R3]),
    setof(q4(N, S, M, MS), q4(N, S, M, MS), R4),
    format("Q4 earn more than supervisor: ~w~n", [R4]),
    setof(L-N, q5(N, L), R5),              format("Q5 under JONES (level-name):  ~w~n", [R5]).
