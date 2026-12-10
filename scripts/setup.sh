#!/bin/bash
set -e

echo "=== agentic-dba-iris Setup ==="

# Build IRIS image if needed
docker build -t agentic-dba-iris -f Dockerfile . 2>&1 | tail -5

# Remove containers from previous runs
docker rm -f agentic-dba-iris agentic-dba-webgateway agentic-dba-ttyd 2>/dev/null || true

# Start the full stack (IRIS + Web Gateway + ttyd) via Docker Compose
echo "Starting containers with docker compose..."
docker compose up -d 2>&1 | tail -10

echo "Waiting for IRIS to be healthy..."
for i in {1..30}; do
  STATUS=$(docker inspect agentic-dba-iris --format='{{.State.Health.Status}}' 2>/dev/null || echo "unknown")
  echo "  Attempt $i: $STATUS"
  if [ "$STATUS" = "healthy" ]; then
    break
  fi
  sleep 3
done

echo "Waiting for Web Gateway to be ready..."
for i in {1..30}; do
  STATUS=$(docker inspect agentic-dba-webgateway --format='{{.State.Status}}' 2>/dev/null || echo "unknown")
  echo "  Attempt $i: $STATUS"
  if [ "$STATUS" = "running" ]; then
    break
  fi
  sleep 3
done

echo ""
echo "=== Setup complete! ==="
echo "IRIS superserver:  host port 1972"
echo "IRIS web (via Web Gateway): host port 52792 -> http://localhost:52792"
echo "Management Portal:   http://localhost:52792/csp/sys/UtilHome.csp"
echo "ttyd terminal:       http://localhost:7694"

# Optional: Start ttyd container (already started by docker compose if Dockerfile.ttyd exists)
if [ -f Dockerfile.ttyd ]; then
  echo ""
  echo "ttyd is available on port 7694"
fi
