<!-- Transcriptos reais dos comandos MCP -->

```
> build · nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b

⚙ iris-agentic-dev capability-matrix

{
  "full_name": "SQL System Manager",
  "note": "Use iris_admin action=list_roles for full role definitions.",
  "roles": [
    "%All"
  ],
  "success": true,
  "user": "_SYSTEM"
}
```

```
⚙ iris-agentic-dev tool iris_info --args '{"what": "metadata"}'

{
  "namespace": "USER",
  "result": {
    "content": {
      "api": 8,
      "features": [
        {"enabled": true, "name": "DEEPSEE"},
        {"enabled": true, "name": "ENSEMBLE"},
        {"enabled": false, "name": "HEALTHSHARE"}
      ],
      "id": "A0B3C0D1-717C-11F1-A5FB-AAAE31EAD247",
      "namespaces": ["%SYS", "USER"],
      "version": "IRIS for UNIX (Ubuntu Server LTS for x86-64 Containers) 2026.2 (Build 221U) Fri Jun 26 2026 09:58:52 EDT"
    }
  },
  "success": true,
  "what": "metadata"
}
```

```
⚙ iris-agentic-dev tool iris_global --args '{"action": "list", "global_name": "^PacienteIdx", "max_nodes": 50}'

{
  "defined": true,
  "subscripts": [
    "MRN     1", "MRN     2", "MRN     3", "MRN     4", "MRN     5",
    "MRN     6", "MRN     7", "MRN     8", "MRN     9", "MRN    10",
    "MRN    11", "MRN    12", "MRN    13", "MRN    14", "MRN    15",
    "MRN    16", "MRN    17", "MRN    18", "MRN    19", "MRN    20",
    "MRN    21", "MRN    22", "MRN    23", "MRN    24", "MRN    25",
    "MRN    26", "MRN    27", "MRN    28", "MRN    29", "MRN    30",
    "MRN    31", "MRN    32", "MRN    33", "MRN    34", "MRN    35",
    "MRN    36", "MRN    37", "MRN    38", "MRN    39", "MRN    40"
  ],
  "success": true,
  "truncated": true
}
```
