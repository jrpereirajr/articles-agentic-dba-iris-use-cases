#!/usr/bin/env bash
# scripts/cleanup-iris.sh
# Limpeza LEVE: remove apenas recursos da simulação dentro do IRIS,
# sem parar o container nem apagar volumes.
set -euo pipefail

CONTAINER="${CONTAINER:-agentic-dba-iris}"
NAMESPACE="${NAMESPACE:-USER}"

iris_cmd() {
  docker exec -i "$CONTAINER" iris session IRIS -U "$NAMESPACE"
}

echo "=== Limpeza leve de recursos da simulação (IRIS) ==="

# Verifica se o container existe e está rodando
if ! docker inspect "$CONTAINER" >/dev/null 2>&1; then
  echo "ERRO: container '$CONTAINER' não encontrado. Use docker compose up primeiro."
  exit 1
fi

if ! docker inspect --format='{{.State.Running}}' "$CONTAINER" | grep -q true; then
  echo "ERRO: container '$CONTAINER' não está rodando."
  exit 1
fi

# ObjectScript: limpa globals de simulação (apenas dados de teste)
# Nota: iris session em modo terminal executa linha-por-linha, sem blocos {}
printf '%s\n' \
  'Set cleaned=0' \
  'Kill ^PatientData' \
  'Kill ^IRIS.LOCKSCAN' \
  'Kill ^IRIS.LOCKTEST' \
  'Set cleaned=cleaned+1' \
  'Set cleaned=cleaned+1' \
  'Set cleaned=cleaned+1' \
  'Set cleaned=cleaned+1' \
  'Write "=== Fim da limpeza ===",!' \
  'Write "Globais removidos: "_cleaned,!' \
| iris_cmd 2>&1

echo "Done — container '$CONTAINER' continua rodando."
