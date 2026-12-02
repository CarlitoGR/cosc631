# Week 11 — Deductive Reasoning with Prolog and SQL → AWS EC2 + PySpark

COSC 631 · Database Information Systems II

The same deductive queries (joins, disjunction, recursion, inheritance) are answered three ways —
**Prolog**, **SQL (SQLite/PostgreSQL)**, and **Spark SQL on AWS EC2** — and the answers are checked against each other.
Then Spark + pandas + MLlib are used on a real dataset.

## Assignment → deliverable map

| Assignment item | Where |
|---|---|
| Prolog deductive reasoning (Brass tutorial, ch. 1) | `prolog/family.pl`, `prolog/empdept.pl` |
| Inheritance in Prolog and SQL | `prolog/inheritance.pl`, `sql/inheritance.sql` |
| Generate Prolog code from SQL | `sql_to_prolog.py` → `prolog/empdept_facts.pl` |
| AWS EC2 Ubuntu, `sudo apt update`, AWS CLI, Java | `ec2/bootstrap_ec2.sh` |
| Test `HelloWorld.java` | `java/HelloWorld.java` |
| Apache Spark with Python (PySpark) | `ec2/bootstrap_ec2.sh`, `requirements.txt` |
| pandas → tables → SQL, exercises with data | `spark/spark_exercises.py`, `data/iris.csv` |
| Proof it ran on EC2 | `output/00_host_stamp.txt` (EC2 instance-id) |
| AI tool disclosure | [below](#ai-tool-disclosure) |

```
week11-prolog-sql-ec2-spark/
├── ec2/bootstrap_ec2.sh      apt update/upgrade, AWS CLI v2, OpenJDK 17, HelloWorld, venv + PySpark/pandas/Jupyter
├── run_all.sh                runs every exercise, writes output/ with an EC2 instance-id stamp
├── java/HelloWorld.java      JDK smoke test (Spark runs on the JVM)
├── prolog/family.pl          facts, rules (views), joins, disjunction, recursion
├── prolog/empdept.pl         EMP/DEPT exercises Q1–Q5 as Prolog rules
├── prolog/empdept_facts.pl   GENERATED from sql/empdept.sql by sql_to_prolog.py
├── prolog/inheritance.pl     is-a hierarchy, property inheritance with override
├── sql/empdept.sql           EMP/DEPT schema + data
├── sql/queries.sql           Q1–Q5 in SQL (identical text on SQLite, PostgreSQL, Spark SQL)
├── sql/inheritance.sql       same inheritance logic via WITH RECURSIVE
├── sql_to_prolog.py          SQL tables → Prolog facts
├── spark/spark_exercises.py  pandas ↔ Spark, Spark SQL, semi-naive fixpoint, MLlib
├── data/iris.csv             Fisher's Iris dataset (150 rows)
└── requirements.txt          PySpark 4, pandas 2, PyArrow, JupyterLab
```

## 1. Run it on AWS EC2

1. **Account.** Sign up at <https://aws.amazon.com>. Turn on MFA for the root user, create an IAM admin user, and stop
   using root. Set a **billing alarm / budget** (e.g. $5) under Billing → Budgets.
2. **Launch the instance** (EC2 → Launch instance)
   - Name `spark-lab` · AMI **Ubuntu Server 24.04 LTS (64-bit x86)**
   - Type **m7i-flex.large** or **t3.large** (2 vCPU, 8 GiB). A 1 GiB `t3.micro`/`t2.micro` will run out of memory
     when Spark starts its JVM and Python workers.
   - Key pair: new, RSA, `.pem` — download it once and keep it.
   - Network: allow **SSH (22) from My IP only**. Do not open 8888; Jupyter goes through an SSH tunnel.
   - Storage: 30 GiB gp3.
3. **Connect from the laptop**
   ```bash
   chmod 400 ~/Downloads/spark-lab.pem
   ssh -i ~/Downloads/spark-lab.pem ubuntu@<PUBLIC_IP>
   ```
4. **Get the code onto the instance**
   ```bash
   git clone https://github.com/CarlitoGR/cosc631.git
   cd cosc631/week11-prolog-sql-ec2-spark
   ```
5. **Bootstrap** (about 5 minutes): `bash ec2/bootstrap_ec2.sh && source ~/.bashrc`
6. **AWS CLI.** `aws configure` (IAM user access key, region e.g. `us-east-1`), then `aws sts get-caller-identity`.
   Better practice: attach an IAM role to the instance instead of storing keys on it.
7. **Run everything:** `bash run_all.sh` — results land in `output/`; `output/00_host_stamp.txt` shows the instance-id.
8. **Bring the results back** (from the laptop):
   `scp -i ~/Downloads/spark-lab.pem -r ubuntu@<PUBLIC_IP>:~/cosc631/week11-prolog-sql-ec2-spark/output .`
9. **Optional — Jupyter from the laptop** (James Sharpnack's workflow):
   ```bash
   # EC2:     jupyter lab --no-browser --port 8888
   # laptop:  ssh -i ~/Downloads/spark-lab.pem -N -L 8888:localhost:8888 ubuntu@<PUBLIC_IP>
   # browser: http://localhost:8888   (paste the token printed on EC2)
   ```
10. **Stop the instance when finished** (Instance state → Stop). Stopped instances have no compute charge; the EBS
    volume still bills a small amount until you terminate it.

`pip install pyspark` ships the full Spark runtime (`pyspark` shell, `spark-submit`), so no separate Spark tarball is
needed.

Run locally without EC2: install `swi-prolog`, `sqlite3`, JDK 17+, then `pip install -r requirements.txt` and
`bash run_all.sh`.

## 2. Research summary: deductive reasoning in Prolog vs SQL

| Concept | Prolog | SQL |
|---|---|---|
| Relation / table | facts: `parent(eric, alan).` | `INSERT INTO parent ...` |
| Columns identified by | position | name |
| A variable ranges over | one value (domain calculus) | a whole row (tuple calculus) |
| Derived relation | rule: `man(X) :- person(X, _, m).` | `CREATE VIEW` |
| Join | shared variable: `parent(X, Y), parent(Y, Z)` | `JOIN ... ON` |
| Disjunction | two rules with the same head | `OR` / `IN` / `UNION` |
| Recursion | `ancestor/2`, `manages/2` | `WITH RECURSIVE` (SQL:1999) |
| Missing value | atom `null` — joins on it fail | `NULL` — joins on it fail |
| Evaluation | top-down, depth-first; rule order matters; can loop | bottom-up fixpoint; terminates on finite data |

**Deduction.** Both are logic over relations: a Prolog rule and a SQL view are the same thing — a relation defined by
a query over other relations. The difference is *how* answers are found. Prolog starts at the goal and works backward
(SLD resolution, depth-first), which is why `married_with(X, Y) :- married_with(Y, X).` never terminates. SQL databases
start from the facts and apply rules until nothing new appears (a fixpoint). Section 4 of `spark_exercises.py` shows
that fixpoint round by round (semi-naive evaluation: each round only joins the facts that were new last round).
Datalog is the subset of Prolog with no function symbols, so every program has a finite fixpoint — the bridge between
the two worlds.

**Inheritance** is recursion over an `is_a` graph. `subclass_of/2` is the transitive closure (the same shape as
`ancestor/2`). Property lookup walks up from the object's class, and the **nearest** class that defines the attribute
wins: `hmmwv` overrides `armored = no` with `yes`, and `fuel_truck` overrides `payload_lb` 22000 → 20000. In Prolog
that is `once/1` over the lineage; in SQL it is a recursive CTE plus
`ROW_NUMBER() OVER (PARTITION BY obj, attr ORDER BY depth)`.

**SQL → Prolog.** `sql_to_prolog.py` executes the SQL script and writes one predicate per table, one fact per row,
arguments in column order. `NULL` becomes the atom `null`; because no `emp(null, ...)` fact exists, KING (no manager)
drops out of the Q4 self-join exactly as he does in SQL.

## 3. Results (identical in Prolog, SQLite and Spark SQL)

| # | Question | Answer |
|---|---|---|
| Q1 | Department in Boston | 40 OPERATIONS |
| Q2 | Employees in RESEARCH | 7369 SMITH, 7566 JONES, 7788 SCOTT, 7876 ADAMS, 7902 FORD |
| Q3 | Manager or president | BLAKE, CLARK, JONES, KING |
| Q4 | Earn more than their supervisor | FORD 3000 > JONES 2975; SCOTT 3000 > JONES 2975 |
| Q5 | Managed (in)directly by JONES | round 1: FORD, SCOTT → round 2: ADAMS, SMITH → fixpoint |

Spark / pandas / MLlib (`output/05_spark.txt`):

- **Payroll by department**, pandas and Spark agree: 10 → 3 staff, $8,750 · 20 → 5 staff, $10,875 ·
  30 → 6 staff, $9,400 · 40 → 0 staff.
- **Inheritance**: the Spark SQL recursive CTE returns the same 16 (object, attribute, value) rows as Prolog.
- **Iris logistic regression** (standardized features, 80/20 split, seed 42): 24/24 test rows correct (accuracy 1.000).
- **Iris KMeans k = 3** (labels not used): silhouette 0.645. Setosa forms its own cluster (49/50); versicolor and
  virginica overlap, which is the known structure of this dataset.

## 4. Issues hit and root causes

- **`set -e` + `cmd && echo`** — a false test returns status 1 and kills the script; use `if ... fi` instead.
- **pandas nullable ints → Spark** — without Arrow, `Int64` columns with `NA` become `double`/`NaN`. Fixed by giving
  Spark an explicit schema (`mgr INT`, `comm INT`) and converting `NA` to `None`, so SQL `NULL` survives.
- **PySpark 4.x requires PyArrow ≥ 18** for the pandas fast path; older PyArrow silently falls back to the slow path.
- **Ubuntu 24.04 blocks system-wide `pip install`** (PEP 668) — use a venv (`~/sparkenv`).
- **Recursive CTEs in Spark** use `UNION ALL`. That is safe on a tree (org chart, class hierarchy); on a graph with
  cycles `UNION ALL` never terminates, which is why the semi-naive loop (Q5b) subtracts already-known facts.
- **Prolog Q4** — `Sal > MSal` must come after both `emp/8` goals, or it raises "Arguments are not sufficiently
  instantiated".
- **`married_with(X, Y) :- married_with(Y, X).`** loops forever in Prolog — store the pair once and use two rules.

## AI tool disclosure

Claude (Anthropic) was used as an AI assistant for this assignment, to help write and debug the code and draft this
README. I reviewed the work, ran it on my own AWS EC2 instance (`output/00_host_stamp.txt`), and am responsible for the
submission. No OpenAI tools were used.
