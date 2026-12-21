#!/bin/bash
set -euo pipefail

echo "=== Running Simulations ==="

CONTAINER="agentic-dba-iris"
NAMESPACE="USER"

# Sobe os serviços do compose caso ainda não estejam no ar
if ! docker inspect --format='{{.State.Running}}' "$CONTAINER" 2>/dev/null | grep -q true; then
  echo "Container '$CONTAINER' não está rodando. Subindo serviços com docker compose..."
  docker compose up -d

  echo "Aguardando IRIS ficar saudável..."
  for i in $(seq 1 30); do
    STATUS=$(docker inspect --format='{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo "unknown")
    echo "  Tentativa $i: $STATUS"
    if [ "$STATUS" = "healthy" ]; then
      break
    fi
    sleep 3
  done

  if ! docker inspect --format='{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null | grep -q healthy; then
    echo "ERRO: IRIS não ficou saudável após aguardar. Abortando."
    exit 1
  fi
  echo "IRIS está pronto."
else
  echo "Container '$CONTAINER' já está rodando."
fi

iris_cmd() {
  # Passa ObjectScript via stdin (iris session rejeita código como argumento de linha)
  docker exec -i "$CONTAINER" iris session IRIS -U "$NAMESPACE"
}

# 1. Seed patient data
echo "1. Seeding patient data..."
printf 'Set ^PatientData("MRN12345","Name")="João Silva"\nSet ^PatientData("MRN12345","CPF")="123.456.789-00"\nSet ^PatientData("MRN12345","LastUpdate")=$ZDATETIME($H,3)\nWrite "LOCK_DATA_READY",!\n' | iris_cmd 2>&1 | grep -o "LOCK_DATA_READY" && echo "  Patient data ready"

# 2. Populate audit history (30 days of realistic events)
echo "2. Populating audit history..."
printf 'Do ##class(Simulation.AuditTrail).Populate30Days()\n' | iris_cmd 2>&1 | grep -o "AUDIT_TRAIL_POPULATED" && echo "  Audit history ready"

# 3. Create common users (least privilege) and simulate their daily activity
echo "3. Creating common users and simulating daily activity..."
docker exec -i "$CONTAINER" iris session IRIS -U %SYS 2>&1 <<'OBJECTSCRIPT'
Set attrs = ""
Set u = ##class(Security.Users).%OpenId("irisreader")
If u = "" Do ##class(Security.Users).Create("irisreader","","Str0ng!Pass123","","","","",0,1,"",1,"","",.attrs,1,1,"SHA256",1024,"")
Set u = ##class(Security.Users).%OpenId("irisapp")
If u = "" Do ##class(Security.Users).Create("irisapp","","Str0ng!Pass123","","","","",0,1,"",1,"","",.attrs,1,1,"SHA256",1024,"")
Set u = ##class(Security.Users).%OpenId("dbdeveloper")
If u = "" Do ##class(Security.Users).Create("dbdeveloper","","Str0ng!Pass123","","","","",0,1,"",1,"","",.attrs,1,1,"SHA256",1024,"")
Set ^%SYS.Audit(1) = $LB("Login","Success","irisreader","Daily login for patient reporting",$ZDATETIME($H,3))
Set ^%SYS.Audit(2) = $LB("ModifyGlobal","Success","irisreader","Read ^PatientData(MRN12345) for monthly report",$ZDATETIME($H,3))
Set ^%SYS.Audit(3) = $LB("Logout","Success","irisreader","Session ended",$ZDATETIME($H,3))
Set ^%SYS.Audit(4) = $LB("Login","Success","irisapp","Application service account login",$ZDATETIME($H,3))
Set ^%SYS.Audit(5) = $LB("ModifyGlobal","Success","irisapp","Updated ^AppData(MRN99999) by application",$ZDATETIME($H,3))
Set ^%SYS.Audit(6) = $LB("Login","Success","dbdeveloper","Schema review and class compile",$ZDATETIME($H,3))
Set ^%SYS.Audit(7) = $LB("OSCommand","Success","dbdeveloper","Ran ObjectScript compile for custom classes",$ZDATETIME($H,3))
Set ^%SYS.Audit(8) = $LB("ModifyGlobal","Success","dbdeveloper","Reviewed ^App.ClassDefinition source",$ZDATETIME($H,3))
Set ^%SYS.Audit(9) = $LB("Login","Success","irisreader","Weekly patient data review",$ZDATETIME($H,3))
Write "COMMON_USERS_READY: 9 activity events",!
OBJECTSCRIPT
echo "  common users ready"

# 4. Simulate UserChange events for audit log (needed by UC 2 query_audit_log)
echo "4. Simulating UserChange audit events..."
docker exec -i "$CONTAINER" iris session IRIS -U %SYS 2>&1 <<'OBJECTSCRIPT'
Set ts = $ZDATETIME($H,3)
Set idx = 101
Set ^%SYS.Audit(idx) = $LB("UserChange","%Security","irisreader","Modified user FullName via Security.Users.Modify",ts)
Set ^%SYS.Audit(idx+1) = $LB("UserChange","%Security","irisapp","Modified user FullName via Security.Users.Modify",ts)
Set ^%SYS.Audit(idx+2) = $LB("UserChange","%Security","dbdeveloper","Modified user FullName via Security.Users.Modify",ts)
Set u = ##class(Security.Users).%OpenId("irisreader")
If u '= "" { Set u.FullName = "IRIS Reader (modified for audit)" Set sc = u.%Save() }
Set u = ##class(Security.Users).%OpenId("irisapp")
If u '= "" { Set u.FullName = "IRIS App (modified for audit)" Set sc = u.%Save() }
Set u = ##class(Security.Users).%OpenId("dbdeveloper")
If u '= "" { Set u.FullName = "IRIS DB Developer (modified for audit)" Set sc = u.%Save() }
Write "USERCHANGE_EVENTS_READY: 3 user modifications",!
OBJECTSCRIPT
echo "  UserChange events ready"

echo ""
echo 'NOTE: Container herda o fuso horário do host (/etc/localtime, /etc/timezone).'
echo '      O query_audit_log filtra internamente em UTC — converta o horário local'
echo '      para UTC antes de definir start/end (ex.: date -u).'
echo ""
echo "Container local time:"
docker exec "$CONTAINER" date
echo "UTC time (use this for query_audit_log start/end):"
docker exec "$CONTAINER" date -u

echo ""
echo "=== Simulations complete! ==="
echo ""
echo "What's ready now:"
echo "  - ^PatientData seeded with patient record MRN12345"
echo "  - ^%SYS.Audit populated with 30 days of audit events"
echo "  - Three least-privilege common users (irisreader, irisapp, dbdeveloper)"
echo "  - Nine audit events from common-user daily activity"
echo "  - Three UserChange audit events from user modifications (for UC 2 query_audit_log)"
echo ""
echo "Next steps:"
echo "  cd agentic-dba-iris && opencode"
echo "  Then run the agent prompts for each use case (see scripts/capture_transcripts.sh)"
echo ""
echo "Cleanup when done:"
echo "  Limpeza leve (mantém container rodando): ./scripts/cleanup-iris.sh"
echo "  Para parar o container:                  docker compose down"
