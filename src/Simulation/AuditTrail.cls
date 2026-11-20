Class Simulation.AuditTrail
{
    /// Popula %SYS.Audit com 30 dias de eventos realistas (via global direto)
    ClassMethod Populate30Days() As %Status
    {
        Set startDate = $H - 30
        Set idx = 0
        
        For day=0:1:29 {
            Set curDate = startDate + day
            
            For svc = "_SYSTEM","_SYSTEM" {
                For login=1:1:$RANDOM(5)+3 {
                    Set idx = idx + 1
                    Set ts = $ZDATETIME(curDate + $RANDOM(86400)\86400, 3)
                    Set ^%SYS.Audit(idx) = $LB("Login","Success",svc,"Login successful",ts)
                    Set idx = idx + 1
                    Set ^%SYS.Audit(idx) = $LB("Logout","Success",svc,"Logout successful",ts)
                }
            }
            
            If (day # 7) = 0 {
                For i=1:1:$RANDOM(2)+1 {
                    Set idx = idx + 1
                    Set ts = $ZDATETIME(curDate + $RANDOM(86400)\86400, 3)
                    Set ^%SYS.Audit(idx) = $LB("ModifyConfig","Success","_SYSTEM","Modified ^%SYS:GlobalBufferSize from 256 to 512",ts)
                    Set idx = idx + 1
                    Set ^%SYS.Audit(idx) = $LB("ModifyConfig","Success","_SYSTEM","Modified ^%SYS:ServiceConfig HTTPPort 52773->52778",ts)
                }
            }
            
            For i=1:1:$RANDOM(10)+5 {
                Set idx = idx + 1
                Set ts = $ZDATETIME(curDate + $RANDOM(86400)\86400, 3)
                Set ^%SYS.Audit(idx) = $LB("ModifyGlobal","Success","_SYSTEM","Global ^PatientData(MRN12345) modified",ts)
            }
        }
        
        For i=1:1:15 {
            Set idx = idx + 1
            Set ts = $ZDATETIME($H - 1 + $RANDOM(3600)\86400, 3)
            Set ^%SYS.Audit(idx) = $LB("Login","Failed","unknown_user","Invalid password for unknown_user",ts)
        }
        
        Write "AUDIT_TRAIL_POPULATED: ", idx, " events over 30 days", !
        Quit $$$OK
    }
}