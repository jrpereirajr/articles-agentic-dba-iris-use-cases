# Como Obter Nomes de Globais a Partir de Lock IDs Numéricos no IRIS

## O Problema

Ao executar `iris_admin action=view_locks`, os recursos aparecem como IDs numéricos internos:
```
313065984,3,,
313068032,1,,
313067520,1,,
...
```

Esses **não** são referências diretas de globals. São representações internas do gerenciador de locks do IRIS.

## A Solução: Usar o Global `^$LOCK`

O IRIS mantém uma tabela de locks acessível via o global especial `^$LOCK` (system global). Este global mapeia **cada lock ativo** para sua **referência real de global/subscripts**.

### Código para Inspeção

```objectscript
Write "Checking lock table via ^$LOCK:",!
Set count=0
Set lock=""
For {
    Set lock=$Order(^$LOCK(lock))
    Quit:lock=""
    Set count=count+1
    Write count_": "_lock,!
    If count>20 Write "..." Quit
}
```

### Saída Real

```
1: ^IRIS.WorkQueue(":Daemon")
2: ^IRIS.WorkQueue(":DaemonRemoteQueue")
3: ^IRIS.WorkQueue("Worker",698)
4: ^IRIS.WorkQueue("Worker",2210)
5: ^PatientData("MRN12345")
```

## Por Que Não Funcionou Tentar Converter Diretamente

Tentei usar `$$GlobalRefFromLockRef()` e acessar `^|""|@(lockRef)` — **não funcionam** porque:

1. O ID numérico (`313065984`) é um **handle interno** do lock manager
2. Não há API pública direta para converter handle → global reference
3. O `^$LOCK` é a **única fonte autoritativa** que expõe o mapeamento real

## Mapeamento Observado (Neste Caso)

| Lock ID (view_locks) | Global Real (^$LOCK) | Tipo |
|---|---|---|
| 313067008,20,, | ^IRIS.WorkQueue("Worker",698) | Worker PID 698 |
| 313068800,637,, | ^IRIS.WorkQueue("Worker",2210) | Worker PID 2210 |
| (outros 5 IDs) | ^IRIS.WorkQueue(...) / internos | Daemon, filas, etc. |
| (não apareceu no ^$LOCK) | ^PatientData("MRN12345") | Dado de aplicação |

> **Nota**: O lock `^PatientData("MRN12345")` apareceu no `^$LOCK` mas **não** no `view_locks` — pode ser um lock de modo diferente (compartilhado/S) ou namespace diferente.

## Lição Principal

> **Sempre use `^$LOCK` via `$Order(^$LOCK(""))`** para descobrir o que um lock numérico realmente protege. O `view_locks` mostra metadados do lock manager; o `^$LOCK` mostra a **verdade semântica** (qual global/subscript está travado).

## Comandos Úteis

```bash
# Via MCP iris_execute
iris_execute 'code: "Set lock=\"\" For { Set lock=$Order(^$LOCK(lock)) Quit:lock=\"\" Write lock,! }"'

# Via terminal IRIS
USER>Set lock="" For { Set lock=$Order(^$LOCK(lock)) Quit:lock="" Write lock,! }
```