#!/usr/bin/env bash
# Debug INSERT issue in Simulation classes

CONTAINER="agentic-dba-iris"
NS="USER"

echo "=== Test simple INSERT via dynamic SQL ==="
docker exec "$CONTAINER" bash -c "iris session IRIS -U $NS << 'EOF'
Set stmt = ##class(%SQL.Statement).%New()
Set status = stmt.%Prepare(\"INSERT INTO Simulacao.PacienteIdx (ID, MRN, Name, CPF) VALUES (?, ?, ?, ?)\")
Write \"Prepare status: \", \$SYSTEM.Status.GetErrorText(status), !
Set rset = stmt.%Execute(1, \"TEST001\", \"Test Patient\", \"123.456.789-00\")
Write \"Execute SQLCODE: \", rset.%SQLCODE, !
Write \"ROWCOUNT: \", rset.%ROWCOUNT, !
Write \"DONE\"
EOF"