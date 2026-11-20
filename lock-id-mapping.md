# Lock ID → Global Name: How the Numeric `resource` Values Are Resolved

**Date:** 2026-11-17
**Instance:** IRIS 2026.2 (Build 221U), `localhost:52792`
**Scope:** read-only. No lock was released except the ones created for the experiment below.

---

## TL;DR

`iris_admin action=view_locks` (and `%SYS.Process`-style listings) report the field `resource` as a string such as `313065984,3,,`. That is **not** a global reference and **not** a name of any kind — it is the lock table's internal `DelKey`, the handle used to address the entry.

The readable name lives in the same row of a different API: `%SYS.LockQuery:List` returns **both** `DelKey` and `LockString`, plus `Owner`, `Mode`, `Counts` and `FullReference`. So the resolution is a join on `DelKey`, not a decoding.

```objectscript
Set rs=##class(%ResultSet).%New("%SYS.LockQuery:List")
Do rs.Execute("")
For  Quit:'rs.Next()  Write rs.Get("Owner")," | ",rs.Get("Mode")," | ",rs.Get("Counts")," | ",rs.Get("DelKey")," | ",rs.Get("LockString")," | ",rs.Get("FullReference"),!
```

```
495 | X | 1 | 313065984,3,, | ^ISC.LMFMON("License Monitor") | ^["^^/usr/irissys/mgr/"]ISC.LMFMON("License Monitor")
655 | X | 1 | 313067520,1,, | ^ISC.Monitor.System | ^["^^/usr/irissys/mgr/"]ISC.Monitor.System
654 | X | 1 | 313067008,1,, | ^TASKMGR | ^["^^/usr/irissys/mgr/"]TASKMGR
653 | X | 1 | 313066496,7,, | ^IRIS.WorkQueue(":Daemon") | ^["^^/usr/irissys/mgr/irislocaldata/"]IRIS.WorkQueue(":Daemon")
```

---

## 1. What `view_locks` actually reports

`view_locks` is a convenience wrapper. Every field it returns maps to a column of the lock table — but not to the column the label suggests. Verified against `%SYS.LockQuery:List` on the same instance:

| `view_locks` field | Actual meaning | Evidence |
|---|---|---|
| `lock_type` | lock mode (`X` = exclusive, `S` = shared) | equals `List.Mode` for every row |
| `lock_mode` | always empty in this build | `List.Flags` is also empty here |
| `owner_pid` | owning process ID | equals `List.Owner` |
| `owner_username` | **lock count**, not a user | a lock held twice incrementally reports `2`; a third increment made it `3` while the owning PID stayed `22513` |
| `resource` | **`DelKey`**, the internal lock handle | byte-for-byte identical to `List.DelKey` |

That last row is the whole problem: the payload the tool labels `resource` is an address-like handle, so anything reading only this output has no way to know what is locked.

The first observation that pinned it down was an exact-string comparison between the two APIs — the ten daemon rows matched one-for-one, same `DelKey`, same owner PID (the `List` snapshot additionally showed a transient lock held by the query process itself, see section 5):

```
view_locks: 495 → "313065984,3,,"
List      : 495 → DelKey "313065984,3,,", LockString ^ISC.LMFMON("License Monitor")
```

---

## 2. The API that carries both halves

`%SYS.LockQuery` is the documented read interface for the lock table ("Provide Interface for users to read lock table information in the system. %SYS.Lock is used to perform management operations"). The `List` query returns one row per **(lock, owner)** pair with these columns:

| Column | Example | Notes |
|---|---|---|
| `DelKey` | `313083648,423,,` | the handle `view_locks` calls `resource` |
| `Owner` | `22513` | PID |
| `Mode` | `X` / `S` | |
| `Flags` | *(empty)* | |
| `Counts` | `1`, `2` … | incremental lock count for that owner |
| `Sfn` | `7` | namespace/database file number the global resolves to |
| `LockString` | `^DocDemo("alpha")` | **the name**, without the database prefix |
| `FullReference` | `^["^^/usr/irissys/mgr/user/"]DocDemo("alpha")` | name plus the resolved database directory |

Two properties matter in practice:

- **It is instance-wide.** Running `List` from `USER` still returns the `%SYS` locks (`^ISC.LMFMON`, `^TASKMGR`, …). The lock table is one table for the instance; namespace only decides where `^Name` resolves to.
- **Global locks carry their database.** `FullReference` prefixes `^["^^<dir>/"]`, which is how the same global name in two namespaces stays two distinct locks. `LockString` deliberately omits it.

---

## 3. Recipes

All snippets are terminal-compatible ObjectScript (no `{}` blocks), so they work in `iris session`, ttyd, a WebSocket terminal, and `iris_execute`.

### 3.1 Whole table, readable

```objectscript
Set rs=##class(%ResultSet).%New("%SYS.LockQuery:List")
Do rs.Execute("")
For  Quit:'rs.Next()  Write rs.Get("Owner")," | ",rs.Get("Mode")," | ",rs.Get("DelKey")," | ",rs.Get("LockString"),!
```

### 3.2 One known ID from `view_locks`

```objectscript
Set id="313073920,3117,,"
Set rs=##class(%ResultSet).%New("%SYS.LockQuery:List")
Do rs.Execute("")
For  Quit:'rs.Next()  If rs.Get("DelKey")=id Write rs.Get("LockString")," (pid ",rs.Get("Owner"),")",!
```

If the ID came from an older snapshot, its serial component may already have moved (see section 4). Match on the first component instead:

```objectscript
Set id="313073920,3117,,"
Set key=$Piece(id,",",1)
Set rs=##class(%ResultSet).%New("%SYS.LockQuery:List")
Do rs.Execute("")
For  Quit:'rs.Next()  If $Piece(rs.Get("DelKey"),",",1)=key Write rs.Get("LockString")," (pid ",rs.Get("Owner"),")",!
```

### 3.3 Names only, no IDs

`^$LOCK` is a structured system variable whose first-level subscripts are lock names. Enumerating it is enough when you do not need the handle:

```objectscript
Set l="" For  Set l=$Order(^$Lock(l)) Quit:l=""  Write l,!
```

```
^DocDemo("alpha")
^DocDemo("beta")
^IRIS.WorkQueue(":Daemon")
^IRIS.WorkQueue("Worker",696)
...
```

For a known name it also exposes per-lock metadata. The correct syntax is `^$LOCK(lock_name, info_type)`, where `info_type` is a keyword such as `OWNER`, `MODE`, or `COUNTS`:

```objectscript
Set nm="^DocDemo(""beta"")"
Write ^$LOCK(nm,"OWNER"),!   ; 22513
Write ^$LOCK(nm,"MODE"),!    ; X
```

Note `^$LOCK` is a *namespace-relative* name lookup (`^$|"USER"|LOCK(...)` for another namespace), while the lock table it reads is still the instance-wide one.

What `^$LOCK` cannot do is go the other way: it is keyed by name, so a `DelKey` is not an input it accepts.

---

## 4. Anatomy of the numeric ID

Everything below was measured on a scratch global in `USER`, locked from a WebSocket terminal (PID `22513`), then inspected from a different process.

Setup:

```objectscript
Lock +^DocDemo("alpha")      ; 1
Lock +^DocDemo("beta")       ; 1
Lock +^DocDemo("beta")       ; 1 again → count 2
Lock +^DocDemo("gamma")      ; 1
```

`view_locks` for that PID (with the mislabeled column shown next to the List value):

| `resource` | `owner_username` | `LockString` | `Counts` |
|---|---|---|---|
| `313083648,421,,` | 1 | `^DocDemo("alpha")` | 1 |
| `313073920,3117,,` | **2** | `^DocDemo("beta")` | **2** |
| `313068032,2255,,` | 1 | `^DocDemo("gamma")` | 1 |

Then the same lock was released and re-acquired:

```objectscript
Lock -^DocDemo("alpha")   ; 1
Lock +^DocDemo("alpha")   ; 1
```

```
before: ^DocDemo("alpha")=313083648,421,,
after:  ^DocDemo("alpha")=313083648,423,,
```

And a third incremental lock on `beta` moved `view_locks.owner_username` from `2` to `3`, while `List.Counts` went `2 → 3`, leaving the `DelKey` serial `3117` untouched.

Conclusions:

| Component | Behaviour | How to treat it |
|---|---|---|
| `313083648` | stable while the entry exists; survived a release/re-acquire of the same name | usable as a short-lived join key |
| `421 → 423` | advances as the entry is modified (release + re-acquire = +2); **not** the lock count and not a hash of the name | opaque; do not interpret |
| `,,` | two empty trailing fields | placeholders |

A real-world confirmation of the moving serial: the work-queue daemon lock `^IRIS.WorkQueue(":Daemon")` was `313066496,5,,` in the 09:28 audit of this same instance and `313066496,7,,` later the same morning, while the first component never changed.

There is no public decode function for these values, and nothing in the format is documented — which is why the join table, not the number, is the answer.

---

## 5. Pitfalls

- **Full-string joins go stale.** The serial component changes on lock/unlock activity, so a `DelKey` captured by `view_locks` may no longer match `List` a moment later. Prefer the first component, or take both snapshots in one call.
- **The inspection creates its own locks.** Querying `%SYS.LockQuery:List` runs a SQL cursor, and a listed snapshot can include a shared lock the query process itself holds on `%sqlcq("%SYS","Query",…)`. Compiling a temporary class for `iris_execute` can add short-lived locks too. Both disappear when the call ends.
- **Background churn is normal.** Work-queue worker locks (`^IRIS.WorkQueue("Worker",<pid>)`) come and go with worker processes; a name present in one snapshot can be gone in the next.
- **`owner_username` is a count.** Reading it as an account name is the most likely misinterpretation of `view_locks` output.
- **Namespace vs. database.** Two namespaces that map a global to different databases produce two different locks. Only `FullReference` shows which database a row belongs to.

---

## 6. Verified mapping — 10-lock snapshot (2026-11-17)

| `DelKey` (`resource`) | Owner PID | Mode | Name | Database |
|---|---|---|---|---|
| `313065984,3,,` | 495 | X | `^ISC.LMFMON("License Monitor")` | `/usr/irissys/mgr/` |
| `313067520,1,,` | 655 | X | `^ISC.Monitor.System` | `/usr/irissys/mgr/` |
| `313067008,1,,` | 654 | X | `^TASKMGR` | `/usr/irissys/mgr/` |
| `313066496,7,,` | 653 | X | `^IRIS.WorkQueue(":Daemon")` | `/usr/irissys/mgr/irislocaldata/` |
| `313067776,1,,` | 656 | X | `^IRIS.WorkQueue(":DaemonRemoteQueue")` | `/usr/irissys/mgr/irislocaldata/` |
| `313069056,2,,` | 696 | X | `^IRIS.WorkQueue("Worker",696)` | `/usr/irissys/mgr/irislocaldata/` |
| `313069312,1,,` | 697 | X | `^IRIS.WorkQueue("Worker",697)` | `/usr/irissys/mgr/irislocaldata/` |
| `313071616,1107,,` | 20189 | X | `^IRIS.WorkQueue("Worker",20189)` | `/usr/irissys/mgr/irislocaldata/` |
| `313081344,1686,,` | 20477 | X | `^IRIS.WorkQueue("Worker",20477)` | `/usr/irissys/mgr/irislocaldata/` |
| `313082112,1921,,` | 20708 | X | `^IRIS.WorkQueue("Worker",20708)` | `/usr/irissys/mgr/irislocaldata/` |

Every entry is a system daemon: license monitor, system monitor, task manager, work-queue daemon plus one lock per active worker. No application locks, no contention.

---

## 7. Relationship to `lock-id-to-global.md`

The earlier note in this repo reached the right conclusion (use the lock table, not the numeric ID) but with two claims this experiment contradicts:

1. **"No public API exists for the mapping."** `%SYS.LockQuery:List` is the documented read interface, and it carries `DelKey` and `LockString` in the same row. That is the join this document uses.
2. **"`^$LOCK` is the only authoritative source."** `^$LOCK` enumerates readable names and per-lock metadata (`OWNER`, `MODE`, `COUNTS`), but it is keyed by name, so it cannot resolve a handle you already have. It also cannot be joined to a PID-only listing without the name, which is the original problem.

The mapping table in that file also hints at the moving serial (`313067008,20,,` for the worker `698` entry versus `313067008,1,,` elsewhere): the first component is the identity, the second is not.

---

## Reproduction

```text
# 1. Read the lock table with names
iris_execute (namespace %SYS):
  Set rs=##class(%ResultSet).%New("%SYS.LockQuery:List")
  Do rs.Execute("")
  For  Quit:'rs.Next()  Write rs.Get("Owner")," | ",rs.Get("DelKey")," | ",rs.Get("LockString"),!

# 2. Compare with the numeric-only view
iris_admin action=view_locks

# 3. Optional: create a known lock, then re-run 1 and 2 to see the join live
iris_ws_exec:
  Lock +^DocDemo("alpha") Write $Test,!

# 4. Cleanup
iris_ws_exec:
  Lock -^DocDemo("alpha") Kill ^DocDemo
```
