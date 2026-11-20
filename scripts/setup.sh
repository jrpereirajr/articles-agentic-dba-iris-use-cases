#!/bin/bash
set -e

echo "=== agentic-dba-iris Setup ==="

# Build IRIS image if needed
docker build -t agentic-dba-iris -f Dockerfile . 2>&1 | tail -5

# Start IRIS container
docker rm -f agentic-dba-iris 2>/dev/null || true
docker run -d --name agentic-dba-iris -p 52792:52773 agentic-dba-iris

echo "Waiting for IRIS to be healthy..."
for i in {1..30}; do
  STATUS=$(docker inspect agentic-dba-iris --format='{{.State.Health.Status}}' 2>/dev/null || echo "unknown")
  echo "  Attempt $i: $STATUS"
  if [ "$STATUS" = "healthy" ]; then
    break
  fi
  sleep 3
done

echo "IRIS is ready on port 52792"

# Optional: Start ttyd container
if [ -f Dockerfile.ttyd ]; then
  echo "Building ttyd image..."
  docker build -t agentic-dba-ttyd -f Dockerfile.ttyd . 2>&1 | tail -3
  
  docker run -d --name agentic-dba-ttyd -p 7694:7681 \
    -e NVIDIA_API_KEY=placeholder \
    -e IRIS_HOST=host.docker.internal \
    -e IRIS_WEB_PORT=52792 \
    -e IRIS_USERNAME=_SYSTEM \
    -e IRIS_PASSWORD=SYS \
    -e IRIS_NAMESPACE=USER \
    -e IRIS_WRITE_TOOLS_ENABLED=true \
    -e IRIS_DESTRUCTIVE_TOOLS_ENABLED=true \
    --add-host host.docker.internal:host-gateway \
    -v "$(pwd)/opencode.ttyd.json:/home/opencode/opencode.json:ro" \
    -v /usr/local/bin/iris-agentic-dev:/usr/local/bin/iris-agentic-dev:ro \
    agentic-dba-ttyd
  
  echo "ttyd is ready on port 7694"
fi

echo "Setup complete!"
