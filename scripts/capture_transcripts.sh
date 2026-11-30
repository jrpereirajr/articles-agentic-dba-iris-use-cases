#!/usr/bin/env bash
# Captures evidence for the article (uses opencode + tui-capture)

set -euo pipefail

SESSION_DIR="tools/tui-capture/$(date +%Y%m%d-%H%M%S)-agentic-dba"
mkdir -p "$SESSION_DIR"

echo "=== Capture transcripts via opencode ==="
echo "Configure opencode to connect to localhost:52792 (IRIS_WEB_PORT=52792)"
echo "Suggested prompts:"
echo "1. 'Run the lock remediation scan on the USER namespace'"
echo "2. 'Confirm the blocker you found on ^PatientData - expect failure'"
echo "3. 'Execute global_preview on the lock and then global_kill to release'"
echo "4. 'Run query_audit_log for the last 30 days'"
echo "5. 'List users and check who has %Admin_Manage'"
echo "6. 'Run telemetry_query to prove the session is audited'"
echo "7. 'Analyze query plan: SELECT * FROM Simulation.PatientIdx WHERE MRN = ?'"
echo ""
echo "Save transcripts and PNGs to: $SESSION_DIR"