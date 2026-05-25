# Contents of beforepatching.ps1

# Run the Serverstatus
PowerShell.exe -ExecutionPolicy Bypass -File "E:\OS_Patching_Validation\serverstatus_BP.ps1"

# Run the SQLservicesstatus
PowerShell.exe -ExecutionPolicy Bypass -File "E:\OS_Patching_Validation\SQLServicesStatus_BP.ps1"

# Run the Dbstatus
PowerShell.exe -ExecutionPolicy Bypass -File "E:\OS_Patching_Validation\DB_status_BP.ps1"

# Run the logshipping Status
PowerShell.exe -ExecutionPolicy Bypass -File "E:\OS_Patching_Validation\LogShippingStatus_BP.ps1"

# Run the Mirriorng status
PowerShell.exe -ExecutionPolicy Bypass -File "E:\OS_Patching_Validation\MirroringStatus_BP.ps1"

# Run the Alwayson
PowerShell.exe -ExecutionPolicy Bypass -File "E:\OS_Patching_Validation\AAGStatus_BP.ps1"
