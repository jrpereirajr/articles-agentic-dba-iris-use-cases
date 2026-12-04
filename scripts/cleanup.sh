#!/usr/bin/env bash
set -euo pipefail

echo "=== Cleanup agentic-dba-iris ==="
docker compose down -v 2>/dev/null || true
docker rm -f agentic-dba-iris 2>/dev/null || true
docker rm -f agentic-dba-webgateway 2>/dev/null || true
echo "Done"