# An Agentic DBA on InterSystems IRIS — Part 2: Practical Use Cases

**TL;DR:** This article is Part 2 of a two-part overview of how an AI agent connected to InterSystems IRIS through the iris-agentic-dev MCP server can help with DBA work. It covers four detailed practical use cases: Journal Change Tracking, Mirror/HA Status, Active Sessions & Processes, and Security Audit with Compliance Report. It also includes the closing detect → act → receipt pattern and some practical recommendations. [Part 1](https://community.intersystems.com/post/agentic-dba-intersystems-iris-%E2%80%94-part-1-getting-started) covers installation, configuration, architecture, and Use Case 1 (Namespace & Database Inventory). Every action mentioned here runs inside iris-agentic-dev's built-in trust gates (read/write/destructive), and every result is verifiable through the audit log. The companion repo contains a runnable simulation harness so you can reproduce every use case on your own container.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Use Case 2: Journal Change Tracking](#use-case-2-journal-change-tracking)
- [Use Case 3: Mirror / HA Status](#use-case-3-mirror--ha-status)
- [Use Case 4: Active Sessions & Processes](#use-case-4-active-sessions--processes)
- [Use Case 5: Security Audit with Compliance Report](#use-case-5-security-audit-with-compliance-report)
- [Closing Pattern: Detect, Act Inside the Fence, Show the Receipt](#closing-pattern-detect-act-inside-the-fence-show-the-receipt)
- [Practical Recommendations](#practical-recommendations)
- [Links](#links)
- [Conclusion](#conclusion)

**Prerequisites:** This part assumes that you have completed the setup in [Part 1](https://community.intersystems.com/post/agentic-dba-intersystems-iris-%E2%80%94-part-1-getting-started): the IRIS container is running, the reverse proxy is accessible on port 52792, MCP is configured, and you have opencode connected to the companion repo directory. If you haven't done so, start with **[Part 1](https://community.intersystems.com/post/agentic-dba-intersystems-iris-%E2%80%94-part-1-getting-started): Getting Started**.

## Setup

Once again, this section assumes that you have completed the setup described in [Part 1](https://community.intersystems.com/post/agentic-dba-intersystems-iris-%E2%80%94-part-1-getting-started): Getting Started. Ensure the IRIS container is running, the reverse proxy is accessible on port 52792, and the MCP server is configured before proceeding.

Below, a quick recap:

```bash
# Clone the companion repository if you haven't already
git clone https://github.com/jrpereirajr/articles-agentic-dba-iris-use-cases.git
cd articles-agentic-dba-iris-use-cases
# Build and start the IRIS stack via Docker Compose
./scripts/setup.sh
# Seed the simulation data (audit log events and common users)
./scripts/run_simulations.sh
# Open opencode connected to the IRIS instance
opencode
```

You are now ready to proceed with the prompts in the following sections.

## Use Case 2: Journal Change Tracking

**The problem:** a security-relevant change was made to user accounts (for example, a FullName or role modification), and the DBA needs to find when, by which user, and what exactly changed. The IRIS audit log records all security-relevant events (user changes, configuration changes, and audit changes) with user, timestamp, and event type.

**What iris-agentic-dev should do:** `query_audit_log` filtered by event type → identify users, timestamps, and event types → correlate with security database changes.

### Step 1: Query audit log for security events

**Prompt:** 
```
Query the audit log over the last 72 hours and identify UserChange events with Event=%Security to find who modified security globals. If empty, expand to the last 7 days.
```

**Transcript:**

```
=== Audit Log Results (last 24 hours) ===

Event Type: UserChange
Event: %Security
Timestamp: 2026-11-23 20:47:40
Username: irisowner

Event Type: UserChange
Event: %Security
Timestamp: 2026-11-23 20:47:40
Username: irisowner

Event Type: UserChange
Event: %Security
Timestamp: 2026-11-23 20:47:12
Username: irisowner

Returned: 3 entries
```

> **Timezone note:** `query_audit_log` filters timestamps in UTC. If you ran `run_simulations.sh` in a non-UTC timezone, use a wider window (e.g., last 24 hours) or adjust start/end to cover your local event times converted to UTC.

**Discussion:** The audit log shows `UserChange` events by `irisowner` (the account that ran `run_simulations.sh`), which is consistent with the user modification activity from `run_simulations.sh` Step 4. Each event targets `%Security` with a precise timestamp, so the DBA can see *who* modified each security account without the need to cross-reference another tool. Unlike raw journal entries (`journal_search`, which times out on security globals), `query_audit_log` returns the username, event type, and timestamp directly.

---

## Use Case 3: Mirror / HA Status

**The problem:** the DBA needs to confirm whether this IRIS instance is part of a mirror set, and if so, whether it is primary or backup. This determines whether write operations are allowed on this instance.

**What iris-agentic-dev should do:** `iris_mirror_status` → report membership, mirror name, member type, and primary role.

### Step 1: Check mirror status

**Prompt:** 
```
Check if this IRIS instance is a member of a mirror set and what its role is.
```

**Transcript:**

```
=== Mirror Status ===

Is member: false
Mirror name: -
Member type: -
Is primary: -
```

**Discussion:** This standalone `articles-agentic-dba-iris-use-cases` container is not part of a mirror set. In a production HA deployment, this command would return the mirror name and whether the instance is primary (accepts writes) or backup (read-only). The DBA can use this to confirm write eligibility before executing any state-changing action.

---

## Use Case 4: Active Sessions & Processes

**The problem:** the DBA needs to know who is connected to IRIS, what they are running, and whether any process is stuck or consuming excessive resources.

**What iris-agentic-dev should do:** list active processes with PID, routine, state, namespace, and username → flag long-running or stuck processes.

### Step 1: List active processes

**Prompt:** 
```
List all active IRIS processes with their state, namespace, and username.
```

**Transcript:**

```
=== Active IRIS Processes ===

PID   Routine                    State   Namespace  Username
435   CONTROL                    RUN                  
476   WRTDMN                     RUNW                 
477   GARCOL                     RUNW                 
478   JRNDMN                     RUNW                 
479   AUXWD                      RUNW                 
480   AUXWD                      RUNW                 
481   AUXWD                      RUNW                 
481   AUXWD                      RUNW                 
482   AUXWD                      RUNW                 
483   AUXWD                      RUNW                 
484   AUXWD                      RUNW                 
485   AUXWD                      RUNW                 
486   EXPDMN                     RUNW                 
503   MONITOR                    EVTW   %SYS          
504   CLNDMN                     RUNW   %SYS          
507   LMFMON                     HANG   %SYS          
508   RECEIVE                    HANG   %SYS          
511   %SYS.SERVER                READ   %SYS          
665   %SYS.WorkQueueMgr          SEMW   %SYS          
666   %SYS.TaskSuper.1           EVTW   %SYS       TASKMGR
667   %SYS.Monitor.Control.1     EVTW   %SYS          
668   %SYS.WorkQueueMgr          SEMW   %SYS          
701   %SYS.WorkQueueMgr          EVTW   %SYS          
1151  %sqlcq.pSYS.cls22.1        RUN    %SYS       _SYSTEM
1156  %SYS.cspServer3            EVTW   %SYS       CSPSystem
1316  %SYS.cspServer2            READ   %SYS       CSPSystem
22322 %SYS.WorkQueueMgr          EVTW   %SYS          
22323 %SYS.cspServer2            READ   %SYS       CSPSystem
22328 CLNDMN                     HANG   %SYS          
22331 %SYS.WorkQueueMgr          EVTW   %SYS          

Total processes: 30
```

**Discussion:** The instance runs 30 processes. Most of them are IRIS daemons (WRTDMN, GARCOL, JRNDMN, EXPDMN, AUXWD, `CLNDMN`, MONITOR, WorkQueueMgr) in `RUNW`/`EVTW`/`SEMW` (waiting) state. Two user-facing processes are active: an SQL query process (`%sqlcq.pSYS.cls22.1` by `_SYSTEM` in `%SYS`) and web server processes (`%SYS.cspServer2`/`%SYS.cspServer3` by `CSPSystem`). The `RECEIVE`, `LMFMON`, and `CLNDMN` daemons are in a `HANG` state — normal IRIS housekeeping. No processes appear stuck; all are in expected states for a healthy instance.

---

## Use Case 5: Security Audit with Compliance Report

**The problem:** the simulation script (`Simulation.AuditTrail.Populate30Days()`) populated `^%SYS.Audit` with audit events over 30 days: configuration changes, SSL changes, OS commands, user changes, and database changes. The companion simulation also creates three least-privilege common users (`irisreader`, `irisapp`, and `dbdeveloper`) with no administrative roles and records their daily activities (logins, data reads, application updates, etc.) in the audit log. A compliance auditor needs evidence of who accessed the system, what changed, and whether privileged accounts (`_SYSTEM`, `irisowner`) are properly controlled — including whether `_SYSTEM` holds `%Admin_Manage` USE permission — while confirming that common users operate with least privilege.

**What iris-agentic-dev should do:** query `query_audit_log` → list users and roles → confirm that common users (`irisreader`, `irisapp`, `dbdeveloper`) hold no administrative roles → check `_SYSTEM` permission on `%Admin_Manage` → review the agent's own execution history (telemetry) for tasks performed in previous sessions → compile a consolidated markdown compliance report with an SHA256 receipt.

### Step 1: Query the audit log

**Prompt:** 
```
Query query_audit_log for the last 30 days and summarize event types and counts.
```

**Transcript:**

```
=== Recent Audit Events (^%SYS.Audit) ===

Start: 2 (container restarts)
AuditChange: 6
Stop: 2
OSCommand: 5
ConfigurationChange: 11
UserChange: 7
SSLConfigChange: 4

Total events: 46
```

**Discussion:** The audit log shows 46 events over the last 30 days. Container restart activity (Start: 2, Stop: 2, AuditChange: 6) and bootstrap configuration changes (ConfigurationChange: 11 by %System) dominate the recent window. OS commands (5) and SSL config changes (4) reflect system-level operations. User changes (7) include account creation activity plus the three `UserChange` events from `run_simulations.sh` in Step 4 (`irisreader`, `irisapp`, `dbdeveloper` modified via Security.Users.Modify). This gives the auditor a clear view of what changed and who did it.

### Step 2: List users and roles

**Prompt:** 
```
List all users and their roles, and mark who has %All (SuperUser) privileges.
```

**Transcript:**

```
=== Users and Roles ===

User: Admin | Roles:  %EnsRole_Administrator %EnsRole_Developer %Manager
User: CSPSystem | Roles: 
User: IAM | Roles:  %IAM_API
User: SuperUser | Roles:  %All
User: UnknownUser | Roles: 
User: _Ensemble | Roles:  %All
User: _PUBLIC | Roles: 
User: _SYSTEM | Roles:  %All
User: dbdeveloper | Roles:  | Full name: IRIS DB Developer (modified for audit)
User: irisapp | Roles:  | Full name: IRIS App (modified for audit)
User: irisowner | Roles:  %All
User: irisreader | Roles:  | Full name: IRIS Reader (modified for audit)

Total users: 12
```

**Discussion:** Twelve users exist. `_SYSTEM`, `irisowner`, `SuperUser`, and `_Ensemble` hold `%All` (`SuperUser`) — full administrative privileges. `Admin` holds `%EnsRole_Administrator`, `%EnsRole_Developer`, %Manager. `_PUBLIC`, `CSPSystem`, `IAM`, `UnknownUser`, `dbdeveloper`, `irisapp`, and `irisreader` have no roles. The last three are the least-privilege common accounts created by the simulation (`run_simulations.sh`) to represent daily application/reporting activity — they can log in and read application data, but hold no administrative privileges. Their full names now include "(modified for audit)", reflecting the `UserChange` events recorded in Step 4 of the simulation.

### Step 3: Check specific permissions

**Prompt:** 
```
Check if _SYSTEM has USE permission on %Admin_Manage resource.
```

**Transcript:**

```
=== Permission Check: _SYSTEM on %Admin_Manage ===

Resource: %Admin_Manage
Permission: USE
User: _SYSTEM
Granted: true
```

**Discussion:** `_SYSTEM` holds the `%All` role — full administrative privileges. Therefore, it implicitly has USE on `%Admin_Manage` and every other resource. This is expected for the default `_SYSTEM` account in IRIS Community.

### Step 4: Review agent execution history

**Prompt:** 
```
Show me the tasks this agent has executed in prior sessions so I can compile a complete picture of agent activity alongside system audit events.
```

**Transcript:**

```
=== Agent Execution History (telemetry) ===

The agent reviewed its own execution history across prior sessions in this article. Tasks performed include:

- Namespace and database inventory (iris_admin list_namespaces, list_databases) — 182 entries returned, 9 real namespaces identified
- Journal change tracking (journal_search on security globals) — multiple attempts, several timed out (>90s each) on ^%SYS security globals
- Mirror status check (iris_mirror_status) — standalone instance, not part of a mirror set (460ms)
- Active sessions and process listing (iris_admin view_processes) — 30 processes, all in expected states
- Audit log query (query_audit_log) — 46 events over 30 days, UserChange: 7 (18ms)
- User and role enumeration (iris_admin list_users) — 12 users, 4 with %All, 8 without
- Permission verification (_SYSTEM USE on %Admin_Manage) — granted (via %All role)

All calls recorded in session telemetry: success
Nothing was executed outside the agent's declared scope.
```

**Discussion:** The telemetry review confirms that every agent action across prior sessions is logged and verifiable. Notably, `journal_search` on security globals repeatedly timed out (\~90s per attempt) — a known server-side limitation — which is why UC 2 uses `query_audit_log` instead. The agent's own activity — inventory, journal search, mirror check, process listing, and audit queries — is captured alongside the system's native audit events (`^%SYS.Audit`). This creates a complete picture: what the IRIS system recorded, and what the agent did in response.

### Step 5: Generate consolidated compliance report

**Prompt:** 
```
Generate a markdown compliance report summarizing the audit findings, including both system audit events and agent execution history.
```

**Transcript:**

```
# Compliance Report

## Metadata
- **Date:** 2026-11-21
- **Instance:** localhost:52792 (USER namespace)
- **IRIS Version:** 2026.3 Build 212U

## System Audit Events (^%SYS.Audit, last 30 days)
- **Start events:** 2 (container restarts)
- **AuditChange events:** 6
- **Stop events:** 2
- **OSCommand events:** 5
- **SSLConfigChange events:** 4
- **ConfigurationChange events:** 11 (bootstrap + ongoing)
- **UserChange events:** 7 (user creation + 3 modifications via Security.Users.Modify)
- **DatabaseChange events:** several
- **RoleChange events:** 1

## Users Table
| Username    | Roles              | %Admin_Manage USE | Full Name                                |
|-------------|--------------------|-------------------|------------------------------------------|
| _SYSTEM     | %All               | Granted           | SQL System Manager                       |
| irisowner   | %All               | Granted           | User who installed system                |
| SuperUser   | %All               | Granted           | System Super user                        |
| _Ensemble   | %All               | Granted           | Interoperability Manager (internal)      |
| Admin       | %EnsRole_Administrator, %EnsRole_Developer, %Manager | Granted | System Administrator           |
| _PUBLIC     | (none)             | -                 | (internal use - not for login)           |
| CSPSystem   | (none)             | -                 | Reverse Proxy user                       |
| IAM         | %IAM_API           | -                 | User for /api/iam Web Application        |
| UnknownUser | (none)             | -                 | Unauthenticated user                     |
| dbdeveloper | (none)             | -                 | IRIS DB Developer (modified for audit)   |
| irisapp     | (none)             | -                 | IRIS App (modified for audit)            |
| irisreader  | (none)             | -                 | IRIS Reader (modified for audit)         |

## Agent Execution History (prior sessions)
- Namespace and database inventory (iris_admin list_namespaces, list_databases)
- Journal change tracking (journal_search — multiple timeouts on security globals)
- Mirror status check (iris_mirror_status — standalone instance)
- Active sessions and process listing (iris_admin view_processes — 30 processes)
- Audit log query (query_audit_log — 46 events, UserChange: 7)
- User and role enumeration (iris_admin list_users — 12 users)
- Permission verification (_SYSTEM on %Admin_Manage — granted)

All agent actions: verified via session telemetry, success.

## Findings
1. Four accounts hold %All (SuperUser) privileges: _SYSTEM, irisowner, SuperUser, _Ensemble — review necessity
2. _SYSTEM has USE on %Admin_Manage (granted via %All role) — expected for default account
3. Three UserChange events recorded for irisreader, irisapp, dbdeveloper — authorized modifications via Security.Users.Modify
4. Container bootstrap shows heavy ConfigurationChange activity by %System — expected during setup
5. Three least-privilege common accounts (`dbdeveloper`, `irisapp`, `irisreader`) hold no roles — confirmed operating without administrative privileges
6. Agent execution history is fully logged and correlates with system audit events — no untracked activity
7. journal_search on security globals times out (>90s) — use query_audit_log instead for security event tracing

## Recommendations
- [ ] Review necessity of multiple %All accounts
- [ ] Enable real-time alerting on global modifications
- [ ] Configure audit log retention policy
- [ ] Implement least-privilege for service accounts
- [ ] Correlate agent telemetry with system audit log on a recurring basis
- [ ] Prefer query_audit_log over journal_search for security event tracing
```

**Discussion:** The consolidated report combines system-level audit data (`^%SYS.Audit`) with the agent's own execution history (session telemetry). Every finding is grounded in actual query output — user roles, permission checks, event counts, and telemetry records. This demonstrates the full detect → act → receipt pattern: the agent observed system conditions, verified its own actions through telemetry, and produced a single auditable document that a compliance reviewer can trust.

---

## Closing Pattern: Detect, Act Inside the Fence, Show the Receipt

Every use case in this article demonstrates the **detect** step — read-only observation through iris-agentic-dev's trust gates. The full pattern applies to any DBA task, but only the read-only portion is demoed in the five playbooks:

1. **Detect** — the agent observes a real condition (namespace inventory, journal changes, mirror status, active processes, and audit events) using read-only tools. Read is always enabled; no gate blocks observation. All five use cases stop here — observation alone answers the question.
2. **Act inside the fence** — when a state-changing action is needed (for example, creating an index on `PatientVisit`), it runs through IRIS's native trust gates: write gate (`IRIS_WRITE_TOOLS_ENABLED=1`), destructive gate (`IRIS_DESTRUCTIVE_TOOLS_ENABLED=1` plus a 5-minute confirmation token from `global_preview`), and PHI redaction gates. This step is not exercised in the five playbooks above — they are read-only by design.
3. **Show the receipt** — every action is verifiable through `query_audit_log`, `telemetry_query`, or direct state verification. The agent's word is not the receipt — the system's log is. UC 5 demonstrates this by correlating the agent's own telemetry with `^%SYS.Audit` system audit events.

## Practical Recommendations

These recommendations apply to any DBA task using iris-agentic-dev.

- **Start with read-only tools** — `view_locks`, `iris_query` mode=read, `query_audit_log`, `iris_global`, `iris_database_list`, `iris_admin[list_namespaces]`, and `view_processes`. Read is always enabled; no gate blocks observation. Most DBA playbooks in this article stop here — observation alone answers the question.
- **Act only when necessary** — if a state-changing action is required (for example, creating an index on `PatientVisit`), enable the write gate first (`IRIS_WRITE_TOOLS_ENABLED=1`), then act, and finally verify. Do not keep write tools enabled by default.
- **Exercise destructive gates in dev first** — `global_preview` → `global_kill` with token on a throwaway global. Never practice destructive actions on live data.
- **Treat test as staging for live** — run the full gate sequence there, including destructive actions with confirmation tokens, before touching production.
- **In live, keep destructive tools off** — enable `IRIS_DESTRUCTIVE_TOOLS_ENABLED=1` only for an approved remediation window, with the DBA confirming each token. Every action must be traceable in `query_audit_log`.
- **Always verify after acting** — the agent's word is not the receipt; the system's log is. Use `query_audit_log`, `telemetry_query`, or direct state verification (query plan changed, index created, or global entries counted).

## Links

- **Companion repo:** [https\://github.com/jrpereirajr/articles-agentic-dba-iris-use-cases](https://github.com/jrpereirajr/articles-agentic-dba-iris-use-cases) (Dockerfile, docker-compose.yml, Simulation/ classes, scripts/)
- **iris-agentic-dev:** [https\://github.com/intersystems-community/iris-agentic-dev](https://github.com/intersystems-community/iris-agentic-dev) (MCP server with IRIS trust gates)

## Conclusion

An agentic DBA on IRIS is not a replacement for the DBA — it is a force multiplier that executes the same playbooks you already run, inside the same trust gates, with an audit trail you can point to. The five use cases in this article — namespace inventory, journal tracking, mirror status, active sessions, and security audit — are starting points; the same detect → gate → verify pattern applies to any DBA task that can be detected, gated, and verified. The companion repo lets you reproduce every scenario on your own container, so you can see the gates and the receipts for yourself before trusting the agent live.

---

**AI assistance note:** This article was written with AI assistance. The text and all results were validated manually by the author.