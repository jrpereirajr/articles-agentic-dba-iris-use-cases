Class Simulation.FragmentedIndex
{
    /// Simulates a fragmented index using globals (more reliable than SQL in this environment)
    ClassMethod BuildFragmented() As %Status
    {
        // Creates 50k entries in global ^PatientIdx
        For i=1:1:50000 {
            Set mrn = "MRN"_$JUSTIFY(i,6,"0")
            Set ^PatientIdx(mrn,i) = $ZDATETIME($H,3)
        }
        
        // FRAGMENTATION: Deletes everything and reinserts with a fragmented pattern
        Kill ^PatientIdx
        
        For i=1:1:10000 {
            Set mrn = "MRN"_$JUSTIFY(i,6,"0")
            Set ^PatientIdx(mrn,i) = $ZDATETIME($H,3)
        }
        
        For i=50001:1:90000 {
            Set mrn = "MRN"_$JUSTIFY(i,6,"0")
            Set ^PatientIdx(mrn,i) = $ZDATETIME($H,3)
        }
        
        Write "FRAGMENTED_INDEX_READY: ^PatientIdx has 50k entries (fragmented)", !
        Quit $$$OK
    }
    
    /// Query that demonstrates a table scan (walks the whole global)
    ClassMethod RunSlowQuery() As %Status
    {
        Set count = 0
        Set mrn = ""
        For {
            Set mrn = $Order(^PatientIdx(mrn))
            If mrn = "" Quit
            Set count = count + 1
        }
        Write "Total entries scanned: ", count, !
        Quit $$$OK
    }
}