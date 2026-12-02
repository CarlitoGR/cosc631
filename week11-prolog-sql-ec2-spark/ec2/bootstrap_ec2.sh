#!/usr/bin/env bash
# bootstrap_ec2.sh -- one-shot setup for a fresh Ubuntu 24.04 EC2 instance.
#   apt update/upgrade, build tools, SWI-Prolog, SQLite, AWS CLI v2, OpenJDK 17,
#   HelloWorld.java test, Python venv with PySpark + pandas + Jupyter.
# Usage (on the instance):  bash ec2/bootstrap_ec2.sh && source ~/.bashrc
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV="${HOME}/sparkenv"

echo "==> apt update / upgrade"
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
    build-essential curl unzip git sqlite3 swi-prolog-nox \
    openjdk-17-jdk-headless python3-venv python3-pip

echo "==> AWS CLI v2"
if ! command -v aws >/dev/null 2>&1; then
    tmp="$(mktemp -d)"
    arch="$(uname -m)"   # x86_64 or aarch64
    curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${arch}.zip" -o "${tmp}/awscliv2.zip"
    unzip -q "${tmp}/awscliv2.zip" -d "${tmp}"
    sudo "${tmp}/aws/install"
    rm -rf "${tmp}"
fi
aws --version

echo "==> JAVA_HOME"
JAVA_HOME_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
if ! grep -q "JAVA_HOME=" "${HOME}/.bashrc"; then
    {
        echo "export JAVA_HOME=${JAVA_HOME_PATH}"
        echo "export PATH=\$JAVA_HOME/bin:\$PATH"
    } >>"${HOME}/.bashrc"
fi
export JAVA_HOME="${JAVA_HOME_PATH}"
java -version

echo "==> HelloWorld.java"
build="$(mktemp -d)"
javac -d "${build}" "${PROJECT_DIR}/java/HelloWorld.java"
java -cp "${build}" HelloWorld
rm -rf "${build}"

echo "==> Python venv + PySpark (Ubuntu 24.04 blocks system-wide pip: PEP 668)"
python3 -m venv "${VENV}"
"${VENV}/bin/pip" install --upgrade pip
"${VENV}/bin/pip" install -r "${PROJECT_DIR}/requirements.txt"
grep -q "sparkenv/bin/activate" "${HOME}/.bashrc" || echo "source ${VENV}/bin/activate" >>"${HOME}/.bashrc"
"${VENV}/bin/python" -c "import pyspark, pandas; print('pyspark', pyspark.__version__, '| pandas', pandas.__version__)"

echo "==> done. Next: source ~/.bashrc && bash run_all.sh"
