#!/usr/bin/env bash

set -euo pipefail

echo "=== Generando plan de Terraform ==="

if terraform plan -input=false -detailed-exitcode -out=tfplan; then
    codigo=0
else
    codigo=$?
fi

case "$codigo" in
    0)
        echo "=== Plan correcto: sin cambios ==="
        echo "changes=false" >> "$GITHUB_OUTPUT"
        ;;
    2)
        echo "=== Plan correcto: hay cambios pendientes ==="
        echo "changes=true" >> "$GITHUB_OUTPUT"
        ;;
    *)
        echo "=== Error en terraform plan (codigo $codigo) ==="
        exit "$codigo"
        ;;
esac
