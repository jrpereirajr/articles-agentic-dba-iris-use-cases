---
STATUS: complete v1.7 | validation: COMPLETE
EVIDENCE:
  - docker: agentic-dba-iris (port 52792, IRIS 2026.2 Build 221U, healthy)
  - MCP: iris-agentic-dev connected, write tools enabled
  - Simulation data: audit log events (incl. common-user activity), 12 users
  - Transcripts: real output captured from live IRIS container (Use Case 1)
  - Container IRIS: authenticated as _SYSTEM:SYS
PUBLISH TODO:
  - Final author review and sign-off
---

# An Agentic DBA on InterSystems IRIS — Part 1: Getting Started

**TL;DR:** This article is Part 1 of a two-part overview of how an AI agent connected to InterSystems IRIS through the iris-agentic-dev MCP server can help on DBA work. Part 1 covers installation, configuration, architecture, and a short practical example (Use Case 1: Namespace & Database Inventory) to help you get started. Part 2 covers the remaining four use cases: Journal Change Tracking, Mirror/HA Status, Active Sessions & Processes, and Security Audit with Compliance Report. Every action runs inside iris-agentic-dev's built-in trust gates (read/write/destructive) and every result is verifiable through the audit log. The companion repo contains a runnable simulation harness so you can reproduce every use case on your own container.

## Índice

- [Why an agentic DBA on IRIS](#why-an-agentic-dba-on-iris)
- [Agent Execution Security Gates](#agent-execution-security-gates)
- [Setup](#setup)
- [Configuration details](#configuration-details)
- [Architecture: IRIS + separate reverse proxy](#architecture-iris--separate-reverse-proxy)
- [Use Case 1: Namespace & Database Inventory](#use-case-1-namespace--database-inventory)
- [Links](#links)

**Who this article is for:** InterSystems IRIS DBAs and developers who want to understand what an agentic DBA can actually do, which actions are gated, and how to verify that the agent did the right thing. No prior experience with AI agents is required.

If this is your first time using iris-agentic-dev, start with the companion article **"iris-agentic-dev in Practice: A Test-First Loop on InterSystems IRIS"** (`https://community.intersystems.com/post/iris-agentic-dev-practice-test-first-loop-intersystems-iris`). It walks through the setup — container, MCP registration, connection check, and the first prompts — before you run the DBA playbooks below.

## Why An Agentic DBA on IRIS

The database administration on IRIS involves repetitive, high-stakes tasks: investigating index fragmentation, reviewing audit logs, producing compliance evidence etc. Each traditionally requires the DBA to open the Management Portal and/or IRIS Terminal, run the right utility, interpret the output, and manually record what was done.

An AI agent with a live IRIS connection can execute the same workflow end-to-end.

## Agent Execution Security Gates

But the critical question is trust: how do you know the agent did the right thing — and nothing more?

The iris-agentic-dev MCP server answers with trust gates:

- **Read** is always available (SQL queries, global inspection, lock views).
- **Write** requires `IRIS_WRITE_TOOLS_ENABLED=1`.
- **Destructive** actions (such as `global_kill`) require `IRIS_DESTRUCTIVE_TOOLS_ENABLED=1` plus a confirmation token from `global_preview`, valid for five minutes.
- Every action is auditable through `query_audit_log` and session telemetry.

To use these gates, set `IRIS_WRITE_TOOLS_ENABLED=1` and `IRIS_DESTRUCTIVE_TOOLS_ENABLED=1` in your `.iris-agentic-dev.toml` and opencode environment. These settings are required for anyone who wants iris-agentic-dev to execute destructive operations — see full config examples in the Setup section below; the companion repo also ships `.iris-agentic-dev.toml` and `opencode.json` with these values already set.

## Setup

To configure iris-agentic-dev in your environment, clone the companion repo and run the build via Docker — only if you want to run the article's examples. The companion repo already ships `.iris-agentic-dev.toml` and `opencode.json` configured with the write and destructive gates enabled.

The reader-facing steps are:

```bash
git clone https://github.com/jrpereirajr/articles-agentic-dba-iris-use-cases.git
cd agentic-dba-iris
./scripts/setup.sh
```

`setup.sh` builds the image and starts the stack via Docker Compose: IRIS (superserver only, host port 1973), a reverse proxy container (host port 52792), and the ttyd terminal. IRIS listens on host port **52792 through the reverse proxy** — this is the IRIS web port (not the superserver port). The container ships with simulation classes pre-compiled in the USER namespace.

Access to the Management Portal: `http://localhost:52792/csp/sys/UtilHome.csp`

Then seed the demo state:

```bash
./scripts/run_simulations.sh
```

This populates `^%SYS.Audit` with audit events over 30 days and creates three least-privilege common users (`irisreader`, `irisapp`, `dbdeveloper` with no roles).

The container configures the agent via `.iris-agentic-dev.toml`: write tools and destructive tools are enabled, and `destructive_tools_enabled = true` with the required policy allow-list. After editing the TOML, run `iris-agentic-dev_iris_reload_pool` to apply.

The companion repo already ships opencode configuration ready to use — no manual MCP registration needed. Use these files as-is:

`.iris-agentic-dev.toml`:

```toml
# Configuration for agentic-dba-iris
# Used by iris-agentic-dev MCP server

[iris]
host = "localhost"
port = 52792
namespace = "USER"
username = "_SYSTEM"
password = "SYS"

[gates]
write_tools_enabled = true
destructive_tools_enabled = true

[policy.default]
allow = ["compile", "execute", "query", "search", "docs", "source_control", "debug", "admin", "skill", "kb"]
dataPolicy = "allow"

[policy.prod]
allow = ["query", "search", "docs"]
dataPolicy = "block"
```

> **dataPolicy note:** `dataPolicy = "allow"` in `[policy.default]` enables `view_processes` (and other PHI-capable actions like `iris_global` read). Without it, `view_processes` is blocked — see Use Case 4 for what that looks like and how to resolve it.

`opencode.json`:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "permission": {
    "external_directory": {
      "*": "allow"
    }
  },
  "mcp": {
    "iris-agentic-dev": {
      "type": "local",
      "command": [
        "/usr/local/bin/iris-agentic-dev",
        "mcp"
      ],
      "enabled": true,
      "environment": {
        "IRIS_HOST": "localhost",
        "IRIS_WEB_PORT": "52792",
        "IRIS_USERNAME": "_SYSTEM",
        "IRIS_PASSWORD": "SYS",
        "IRIS_NAMESPACE": "USER",
        "IRIS_WRITE_TOOLS_ENABLED": "1",
        "IRIS_DESTRUCTIVE_TOOLS_ENABLED": "1"
      }
    }
  },
  "autoupdate": false
}
```

IRIS listens on host port **52792 through the reverse proxy**. With these files in place, run the agent prompts below.

## Configuration details

The write gate requires `write_tools_enabled = true` in `.iris-agentic-dev.toml` and `IRIS_WRITE_TOOLS_ENABLED: "1"` in opencode's MCP environment.

The destructive gate requires `destructive_tools_enabled = true` in `.iris-agentic-dev.toml`, `IRIS_DESTRUCTIVE_TOOLS_ENABLED: "1"` in opencode, plus a confirmation token from `global_preview` valid for five minutes before any destructive action such as `global_kill`.

Both gates must be set in both locations (`.iris-agentic-dev.toml` and opencode environment). After editing the TOML, run `iris-agentic-dev_iris_reload_pool` to apply.

## Architecture: IRIS + separate reverse proxy

The example runs on IRIS Community, which includes an embedded web server. However, recent **IRIS Enterprise** images no longer include an embedded web server — the web port must be exposed by a **reverse proxy** in a separate container. The `docker-compose.yml` is already structured for this:

- `iris`: exposes only the superserver (host `1973`). The healthcheck uses `iris session` (terminal), which does not depend on a web server, so it works on both community and enterprise.
- `webgateway`: image `nginx:alpine`, exposes the web port (host `52792` → container `80`) and reverse-proxies to the IRIS web server (`iris:52779`).
- `ttyd`: connects to the webgateway on port `52792` via `IRIS_WEB_PORT`.

To convert the example to IRIS Enterprise, just change the `IMAGE` in the `Dockerfile` (e.g. `containers.intersystems.com/intersystems/iris:2026.1`) — the reverse proxy is already configured and there is no embedded web server in the IRIS container.

### Access to the Management Portal

With the reverse proxy running, the Management Portal is available at:

```
http://localhost:52792/csp/sys/UtilHome.csp
```

The default login is `_SYSTEM` / `SYS`.

### Web port vs. superserver

- **52792** — web port (via reverse proxy nginx). Used by the Management Portal and the agent (`IRIS_WEB_PORT`).
- **1973** — superserver port. Used only internally between containers; exposed on the host for diagnostics and direct terminal access.

## Use Case 1: Namespace & Database Inventory

**The problem.** A new DBA joining the team needs to document the IRIS environment: how many namespaces exist, which databases they map to, and which are system vs. application namespaces.

**What iris-agentic-dev should do.** `iris_admin` `list_namespaces` → `iris_admin` `list_databases` → map namespaces to databases → produce an inventory document.

### Step 1: List namespaces

**Prompt:** 
```
List all namespaces on this IRIS instance with their code and data databases.
```

**Transcript:**

```
=== Namespaces on agentic-dba-iris ===

%SYS: code=IRISSYS, data=IRISSYS
USER: code=USER, data=USER
ENSLIB: code=0, data=/usr/irissys/mgr/enslib/
IRISAUDIT: code=0, data=/usr/irissys/mgr/irisaudit/
IRISLIB: code=0, data=/usr/irissys/mgr/irislib/
IRISLOCALDATA: code=0, data=/usr/irissys/mgr/irislocaldata/
IRISMETRICS: code=0, data=/usr/irissys/mgr/irismetrics/
IRISSECURITY: code=0, data=/usr/irissys/mgr/irissecurity/
IRISTEMP: code=0, data=/usr/irissys/mgr/iristemp/

Total namespaces: 9
```

**Discussion:** The instance has 9 namespaces. `%SYS` and `USER` are the primary administrative namespaces. `ENSLIB` maps to the Ensemble library database. `IRISAUDIT`, `IRISSECURITY`, and `IRISMETRICS` are special-purpose databases for audit, security, and metrics data respectively.

---

> **Next steps:** The remaining four use cases (Journal Change Tracking, Mirror/HA Status, Active Sessions & Processes, and Security Audit with Compliance Report) are covered in **Part 2: Practical Use Cases**.

## Links

- **Companion repo:** https://github.com/jrpereirajr/articles-agentic-dba-iris-use-cases (Dockerfile, docker-compose.yml, Simulation/ classes, scripts/)
- **iris-agentic-dev:** https://github.com/intersystems-community/iris-agentic-dev (MCP server with IRIS trust gates)
- **InterSystems IRIS docs:** https://docs.intersystems.com/iris20262 (official product documentation)

---

**AI assistance note:** This article was written with AI assistance. The text and all results were validated manually by the author.
