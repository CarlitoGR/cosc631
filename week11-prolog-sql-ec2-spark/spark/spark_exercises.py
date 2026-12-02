"""PySpark exercises: SQL -> pandas -> Spark tables, Spark SQL deductive queries, and MLlib.

Sections
    1. Load EMP/DEPT (sql/empdept.sql) through SQLite into pandas, then into Spark temp views.
    2. Payroll by department two ways: pandas groupby vs. Spark DataFrame API.
    3. Q1-Q5 from sql/queries.sql run unchanged on Spark SQL (Q5 is a recursive CTE).
    4. Q5b: the same closure as a semi-naive fixpoint loop on DataFrames (works on any Spark version
       and terminates on cyclic graphs, unlike UNION ALL recursion).
    5. Inheritance: the WITH RECURSIVE query from sql/inheritance.sql run on Spark SQL.
    6. MLlib on Iris: logistic regression (supervised) and KMeans (unsupervised).

Usage:
    python3 spark/spark_exercises.py
"""

from __future__ import annotations

import re
import sqlite3
from pathlib import Path

import pandas as pd
from pyspark.ml import Pipeline
from pyspark.ml.classification import LogisticRegression
from pyspark.ml.clustering import KMeans
from pyspark.ml.evaluation import ClusteringEvaluator, MulticlassClassificationEvaluator
from pyspark.ml.feature import StandardScaler, StringIndexer, VectorAssembler
from pyspark.sql import DataFrame, SparkSession
from pyspark.sql import functions as F

ROOT = Path(__file__).resolve().parent.parent
SQL_DIR = ROOT / "sql"
IRIS_CSV = ROOT / "data" / "iris.csv"
SEED = 42


def banner(title: str) -> None:
    print(f"\n{'=' * 100}\n{title}\n{'=' * 100}")


def sqlite_tables(script: Path, tables: list[str]) -> dict[str, pd.DataFrame]:
    """Run a SQL script in in-memory SQLite and return the named tables as pandas DataFrames."""
    conn = sqlite3.connect(":memory:")
    try:
        conn.executescript(script.read_text(encoding="utf-8"))
        return {t: pd.read_sql_query(f"SELECT * FROM {t}", conn) for t in tables}
    finally:
        conn.close()


def split_queries(script: Path) -> list[tuple[str, str, str]]:
    """Split queries.sql on '-- Qn: title' headers -> [(name, title, sql)]."""
    parts = re.split(r"^-- (Q\w+): (.*)$", script.read_text(encoding="utf-8"), flags=re.MULTILINE)
    blocks = []
    for name, title, body in zip(parts[1::3], parts[2::3], parts[3::3], strict=True):
        sql = "\n".join(ln for ln in body.splitlines() if not ln.lstrip().startswith("--")).strip().rstrip(";")
        blocks.append((name, title.strip(), sql))
    return blocks


EMP_SCHEMA = "empno INT, ename STRING, job STRING, mgr INT, hiredate DATE, sal INT, comm INT, deptno INT"
DEPT_SCHEMA = "deptno INT, dname STRING, loc STRING"


def to_records(pdf: pd.DataFrame) -> list[tuple]:
    """pandas rows -> plain Python tuples; NA/NaN -> None so Spark keeps SQL NULL in INT columns."""
    return [
        tuple(None if pd.isna(v) else (v.item() if hasattr(v, "item") else v) for v in row)
        for row in pdf.itertuples(index=False)
    ]


def section_load(spark: SparkSession) -> tuple[pd.DataFrame, pd.DataFrame]:
    banner("1. SQL -> SQLite -> pandas -> Spark temp views")
    frames = sqlite_tables(SQL_DIR / "empdept.sql", ["emp", "dept"])
    emp_pd, dept_pd = frames["emp"], frames["dept"]
    emp_pd["mgr"] = emp_pd["mgr"].astype("Int64")
    emp_pd["comm"] = emp_pd["comm"].astype("Int64")
    emp_pd["hiredate"] = pd.to_datetime(emp_pd["hiredate"]).dt.date

    spark.createDataFrame(to_records(emp_pd), schema=EMP_SCHEMA).createOrReplaceTempView("emp")
    spark.createDataFrame(to_records(dept_pd), schema=DEPT_SCHEMA).createOrReplaceTempView("dept")
    print(f"pandas emp: {emp_pd.shape}, dept: {dept_pd.shape}")
    spark.table("emp").printSchema()
    spark.table("emp").orderBy("empno").show(truncate=False)
    return emp_pd, dept_pd


def section_payroll(spark: SparkSession, emp_pd: pd.DataFrame, dept_pd: pd.DataFrame) -> None:
    banner("2. Payroll by department: pandas vs Spark (left join keeps empty dept 40)")
    pdf = (
        dept_pd.merge(emp_pd, on="deptno", how="left")
        .groupby(["deptno", "dname"], as_index=False)
        .agg(staff=("empno", "count"), payroll=("sal", "sum"), avg_sal=("sal", "mean"))
    )
    pdf["payroll"] = pdf["payroll"].fillna(0).astype(int)
    pdf["avg_sal"] = pdf["avg_sal"].round(2)
    print("pandas:")
    print(pdf.to_string(index=False))

    sdf = (
        spark.table("dept")
        .join(spark.table("emp"), "deptno", "left")
        .groupBy("deptno", "dname")
        .agg(
            F.count("empno").alias("staff"),
            F.coalesce(F.sum("sal"), F.lit(0)).alias("payroll"),
            F.round(F.avg("sal"), 2).alias("avg_sal"),
        )
        .orderBy("deptno")
    )
    print("\nSpark:")
    sdf.show(truncate=False)
    same = pdf[["deptno", "staff", "payroll"]].values.tolist() == [
        [r.deptno, r.staff, r.payroll] for r in sdf.collect()
    ]
    print(f"pandas == Spark: {same}")


def section_queries(spark: SparkSession) -> None:
    banner("3. Q1-Q5 from sql/queries.sql on Spark SQL (same text as SQLite/PostgreSQL)")
    for name, title, sql in split_queries(SQL_DIR / "queries.sql"):
        print(f"\n{name}: {title}")
        try:
            spark.sql(sql).show(truncate=False)
        except Exception as exc:  # noqa: BLE001 -- report and continue; Q5b covers older Spark
            print(f"  Spark {spark.version} could not run this query: {type(exc).__name__}: {str(exc)[:200]}")


def section_fixpoint(spark: SparkSession) -> None:
    banner("4. Q5b: semi-naive fixpoint -- who is under JONES, round by round")
    emp = spark.table("emp").select("empno", "ename", "mgr").cache()
    jones = emp.filter(F.col("ename") == "JONES").select(F.col("empno").alias("boss"))

    delta = emp.join(jones, emp.mgr == jones.boss).select("empno").distinct()
    total = delta
    level = 1
    while delta.count() > 0:
        names = sorted(r.ename for r in delta.join(emp, "empno").collect())
        print(f"round {level}: new = {names}")
        nxt = emp.join(delta.withColumnRenamed("empno", "boss"), emp.mgr == F.col("boss")).select("empno")
        delta = nxt.subtract(total)  # only facts not derived before -> terminates on cycles
        total = total.union(delta).distinct().cache()
        level += 1
    print(f"round {level}: no new facts -> fixpoint reached")
    print(f"closure = {sorted(r.ename for r in total.join(emp, 'empno').collect())}")


def section_inheritance(spark: SparkSession) -> None:
    banner("5. Inheritance via WITH RECURSIVE on Spark SQL (matches prolog/inheritance.pl)")
    script = SQL_DIR / "inheritance.sql"
    for table, pdf in sqlite_tables(script, ["is_a", "prop", "instance"]).items():
        spark.createDataFrame(pdf).createOrReplaceTempView(table)
    text = script.read_text(encoding="utf-8")
    start = re.search(r"^WITH RECURSIVE", text, flags=re.MULTILINE)
    if start is None:
        raise ValueError(f"no WITH RECURSIVE query found in {script}")
    query = text[start.start() :].strip().rstrip(";")
    try:
        spark.sql(query).show(50, truncate=False)
    except Exception as exc:  # noqa: BLE001
        print(f"  Spark {spark.version} could not run the recursive CTE: {type(exc).__name__}: {str(exc)[:200]}")


def section_ml(spark: SparkSession) -> None:
    banner("6. MLlib on Iris: logistic regression + KMeans")
    iris: DataFrame = spark.read.csv(str(IRIS_CSV), header=True, inferSchema=True)
    iris.groupBy("species").agg(
        F.count("*").alias("n"),
        F.round(F.avg("petal_length"), 2).alias("avg_petal_len"),
        F.round(F.avg("petal_width"), 2).alias("avg_petal_wid"),
    ).orderBy("species").show()

    features = ["sepal_length", "sepal_width", "petal_length", "petal_width"]
    indexer = StringIndexer(inputCol="species", outputCol="label")
    assembler = VectorAssembler(inputCols=features, outputCol="raw")
    scaler = StandardScaler(inputCol="raw", outputCol="features", withMean=True, withStd=True)
    lr = LogisticRegression(featuresCol="features", labelCol="label", maxIter=100)

    train, test = iris.randomSplit([0.8, 0.2], seed=SEED)
    model = Pipeline(stages=[indexer, assembler, scaler, lr]).fit(train)
    pred = model.transform(test)
    accuracy = MulticlassClassificationEvaluator(metricName="accuracy").evaluate(pred)
    labels = model.stages[0].labels
    print(f"Logistic regression: train={train.count()} test={test.count()} accuracy={accuracy:.3f}")
    print("Confusion matrix (rows = actual, cols = predicted):")
    to_name = F.udf(lambda i: labels[int(i)])
    (
        pred.withColumn("predicted", to_name("prediction"))
        .groupBy("species")
        .pivot("predicted", labels)
        .count()
        .fillna(0)
        .orderBy("species")
        .show()
    )

    prep = Pipeline(stages=[assembler, scaler]).fit(iris).transform(iris)
    km = KMeans(k=3, seed=SEED, featuresCol="features").fit(prep)
    clustered = km.transform(prep)
    silhouette = ClusteringEvaluator(featuresCol="features").evaluate(clustered)
    print(f"KMeans k=3 silhouette={silhouette:.3f}  (labels not used for training)")
    clustered.groupBy("prediction").pivot("species").count().fillna(0).orderBy("prediction").show()


def main() -> None:
    spark = (
        SparkSession.builder.appName("cosc631-week11")
        .master("local[*]")
        .config("spark.sql.shuffle.partitions", "4")
        .config("spark.ui.showConsoleProgress", "false")
        .getOrCreate()
    )
    spark.sparkContext.setLogLevel("ERROR")
    print(f"Spark {spark.version} | pandas {pd.__version__}")
    try:
        emp_pd, dept_pd = section_load(spark)
        section_payroll(spark, emp_pd, dept_pd)
        section_queries(spark)
        section_fixpoint(spark)
        section_inheritance(spark)
        section_ml(spark)
    finally:
        spark.stop()


if __name__ == "__main__":
    main()
