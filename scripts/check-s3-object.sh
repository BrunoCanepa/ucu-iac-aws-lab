#!/usr/bin/env bash
# Comprueba existencia y contenido del objeto requerido por el laboratorio AWS.
set -euo pipefail
BUCKET="${1:?bucket}"
EXPECTED="${2:?contenido esperado}"
ACTUAL="$(aws s3 cp "s3://${BUCKET}/evidencia.txt" - --only-show-errors)"
if [[ "$ACTUAL" != "$EXPECTED" ]]; then
  echo "FALLO: evidencia.txt no contiene el contenido esperado" >&2
  exit 1
fi
echo "OK: s3://${BUCKET}/evidencia.txt existe y su contenido es correcto"
