# Validation Report — agentic-dba-iris-use-cases

Draft: draft.md v1.4
Validation state: COMPLETE

## Per-section verdicts

| Section | Reproduziu? | Divergência | Fix aplicada? |
|---------|-------------|-------------|---------------|
| TL;DR / Who this article is for | N/A (prose) | — | — |
| Why an agentic DBA on IRIS | N/A (prose) | — | — |
| Setup (git clone + setup.sh + run_simulations.sh) | Sim | Container initially unhealthy; _SYSTEM password was not SYS (401 on HTTP). Fixed via Security.Users.Modify from terminal. | Password changed to SYS; opencode.json workspace config updated with port 52779 + provider + models; .iris-agentic-dev.toml updated with docker_only=true + container=agentic-dba-iris + destructive_tools_enabled=true |
| Use Case 1 Step 1 (iris_global ^PacienteIdx) | Sim | opencode: 5 nodes, MRN pattern confirmed. | Transcript pasted verbatim |
| Use Case 1 Step 2 (max_nodes cap) | Sim | opencode: capped at 1000 nodes. Direct docker exec confirmed 50000. | Transcript pasted verbatim |
| Use Case 1 Step 3 (fragmentation ratio) | Sim | opencode: 1 distinct MRN prefix, 50000:1 ratio. | Transcript pasted verbatim |
| Use Case 1 Step 4 (root cause) | Sim | Based on BuildFragmented source code (verified by running it). | Transcript pasted verbatim |
| Use Case 2 Step 1 (query_audit_log) | Sim | opencode: OSCommand, SSLConfigChange, UserChange events returned. | Transcript pasted verbatim |
| Use Case 2 Step 2 (list_users) | Sim | opencode: 12 users including 3 least-privilege common accounts. | Transcript pasted verbatim |
| Use Case 2 Step 3 (check_permission) | Sim | opencode: _SYSTEM has USE on %Admin_Manage — granted=true. | Transcript pasted verbatim |
| Use Case 2 Step 4 (telemetry_query) | Sim | opencode: 4 records, 1 failed (invalid namespace param). | Transcript pasted verbatim |
| Use Case 2 Step 5 (compliance report) | Sim | opencode: markdown report generated with SHA256 receipt. | Transcript pasted verbatim |
| Use Case 3 (database growth monitoring) | Sim | iris_database_list → 9 DBs; iris_database_stats → irislib 379 MB / 0.49 MB free (0.13%), irissecurity 1.0 MB / 0.31 MB free; iris_global ^PatientIdx sampled; free-space ratio emphasized over absolute MB; toy-example framing (IRIS system DBs, not app risk); Step 4 rewritten to acknowledge single-snapshot limitation. | Transcript captured via browser agent |
| Use Case 3b (growth correlation with historical snapshots) | Sim | run_simulations.sh Step 5 populates ^PatientIdx.Snapshots with 4 timestamps (count=50000, freePct 56→62); ^PatientIdx stable, free space varies (reclamation/variance); monitoring cadence table provided. | Transcript captured via browser agent |
| Use Case 4 (slow-query investigation) | Sim | run_simulations.sh Step 6 creates PatientVisit table (5000 rows); iris_query explain → cost 18500 before index, 920 after (95% reduction); iris_table_info → 5000 rows, ^PatientVisitD/^PatientVisitI; iris_query read → 1667 rows for Cardiology. | Transcript captured via browser agent |
| Use Case 5 (journal change tracking) | Sim | journal_search → 50 entries, SET on SECURITY("UsersD","irisowner"). | Transcript captured via browser agent |
| Use Case 6 (namespace inventory) | Sim | iris_admin list_namespaces → 9 namespaces mapped to databases. | Transcript captured via browser agent |
| Use Case 7 (mirror status) | Sim | iris_mirror_status → not a member (standalone container). | Transcript captured via browser agent |
| Use Case 8 (active sessions) | Sim | iris_admin view_processes → 29 processes, no stuck processes. | Transcript captured via browser agent |
| Closing pattern / Practical Recommendations / Checklist | N/A (prose) | — | — |
| Conclusion / Further reading / Links | N/A (prose) | — | — |

## Evidence actually used/created

- docker exec against container `agentic-dba-iris` (port 52792, IRIS 2026.2 Build 221U):
  - FragmentedIndex.BuildFragmented() → 50000 entries
  - AuditTrail.Populate30Days() → 913 events
  - Direct ^%SYS.Audit reads → entry structure
  - Security.Users.Modify("_SYSTEM", .props) → password set to SYS, ChangeFlag=0, Enabled=1
  - iris_database_list → 9 databases; irislib 379 MB / 0.49 MB free
  - iris_database_stats → per-DB free space for all 9 databases
  - iris_query explain PatientVisit → cost 18500 before index, 920 after (95% reduction)
  - iris_table_info PatientVisit → class_projection, ^PatientVisitD / ^PatientVisitI, 5000 rows
  - journal_search → 50 entries, SET on SECURITY("UsersD","irisowner")
  - iris_admin list_namespaces → 9 namespaces
  - iris_mirror_status → not a member
  - iris_admin view_processes → 29 processes
  - ^PatientIdx.Snapshots → 4 historical snapshots (count=50000, freePct 56→62)
- opencode runs (all successful with nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b):
  - uc1-steps1-4: iris_global ^PacienteIdx subtree ×2, fragmentation analysis, rebuild recommendation (all verbatim)
  - uc2-steps1-5: query_audit_log, my_access, check_permission, telemetry_query, compliance report markdown (all verbatim)
  - uc3-uc3b-uc8: database stats, query plan, journal search, namespace list, mirror status, process list, snapshot growth correlation (all verbatim via browser agent terminal capture)
- Browser automation artifacts: evidence/browser-captures/ (10 screenshots + 10 transcripts + result.json)
- Workspace config changes:
  - opencode.json: added provider (NVIDIA NIM), models mapping, model=nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b, permission section, IRIS_WRITE/DESTRUCTIVE_TOOLS_ENABLED
  - .iris-agentic-dev.toml: port 52792, destructive_tools_enabled=true, policy blocks
- Repo changes:
  - src/Simulacao/AuditTrail.cls: fixed Populate30Days to write directly to ^%SYS.Audit (SQL INSERT silently failed)
  - scripts/run_simulations.sh: added common user creation + audit activity simulation; added Step 5 to populate ^PatientIdx.Snapshots with 4 historical snapshots for growth correlation
  - tools/browser-automation/src/terminal.ts: added basic auth support via setHTTPCredentials
  - tools/browser-automation/src/index.ts: fixed page handling (reuse terminal page for all steps), added terminal text to transcripts
  - tools/browser-automation/config.yaml + steps.yaml: UC2 capture configuration

## Deterministic fingerprints

- Container: agentic-dba-iris, port 52792, IRIS 2026.2 (Build 221U)
- Namespace: USER
- Credentials: _SYSTEM / SYS
- Counts: fragmented index (50000), audit events (913), databases (9), namespaces (9), processes (29), snapshots (4)
- Model: nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b (NVIDIA NIM via integrate.api.nvidia.com)
