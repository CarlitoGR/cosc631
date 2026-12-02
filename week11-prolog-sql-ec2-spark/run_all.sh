#!/usr/bin/env bash
# run_all.sh -- run every exercise and capture results in output/.
# output/00_host_stamp.txt records the EC2 instance-id (IMDSv2) as proof of where it ran.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
OUT=output
mkdir -p "${OUT}"
if [[ -f "${HOME}/sparkenv/bin/activate" ]]; then
    source "${HOME}/sparkenv/bin/activate"
fi

echo "==> 00 host stamp"
{
    echo "run at: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "host:   $(hostname)"
    echo "os:     $(. /etc/os-release && echo "${PRETTY_NAME}")"
    token="$(curl -fsS -m 2 -X PUT http://169.254.169.254/latest/api/token \
        -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' 2>/dev/null || true)"
    if [[ -n "${token}" ]]; then
        md() { curl -fsS -m 2 -H "X-aws-ec2-metadata-token: ${token}" "http://169.254.169.254/latest/meta-data/$1"; }
        echo "ec2 instance-id:   $(md instance-id)"
        echo "ec2 instance-type: $(md instance-type)"
        echo "ec2 region/az:     $(md placement/availability-zone)"
    else
        echo "ec2: metadata service not reachable (not running on EC2)"
    fi
    if command -v aws >/dev/null; then
        echo "aws cli: $(aws --version 2>&1)"
    fi
} | tee "${OUT}/00_host_stamp.txt"

echo "==> 01 Java HelloWorld"
build="$(mktemp -d)"
javac -d "${build}" java/HelloWorld.java
java -cp "${build}" HelloWorld | tee "${OUT}/01_java_hello.txt"
rm -rf "${build}"

echo "==> 02 SQL -> Prolog facts"
python3 sql_to_prolog.py sql/empdept.sql prolog/empdept_facts.pl | tee "${OUT}/02_sql_to_prolog.txt"

echo "==> 03 Prolog"
for f in family empdept inheritance; do
    swipl -q -g main -t halt "prolog/${f}.pl"
    echo
done | tee "${OUT}/03_prolog.txt"

echo "==> 04 SQL (SQLite)"
{
    sqlite3 -header -column :memory: ".read sql/empdept.sql" ".read sql/queries.sql"
    echo
    sqlite3 -header -column :memory: ".read sql/inheritance.sql"
} | tee "${OUT}/04_sqlite.txt"

echo "==> 05 PySpark"
python3 spark/spark_exercises.py 2>&1 | grep -v -E "WARN|NativeCodeLoader|^Setting default log level|setLogLevel" \
    | tee "${OUT}/05_spark.txt"

echo "==> all outputs in ${OUT}/"
ls -l "${OUT}"
