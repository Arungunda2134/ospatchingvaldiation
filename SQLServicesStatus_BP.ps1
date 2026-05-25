<#
.SYNOPSIS
  This script is used to get SQL services from SQL instances.
.DESCRIPTION
  This script is used to get SQL services from SQL instances.
.PARAMETER ServerListFile
    Path to Text file containing list of SQL instances.
.PARAMETER SQLServerInstance
    Name of the SQLInstance where you want to update service information.
.PARAMETER DataBaseName
    Name of the database where you want to update service information.
.PARAMETER DataBaseTableName
    Name of the database tablew name where you want to update service information.    
.INPUTS
  None
.OUTPUTS
  <Outputs if any, otherwise state None - example: Log file stored in C:\Windows\Temp\<name>.log>
.NOTES
  Version:        1.0
  Author:         Arunkumar Gunda
  Creation Date:  16/07/2019
  Purpose/Change: Initial script development
  
.EXAMPLE
  <Example goes here. Repeat this attribute for more than one example>
#>
Param(
    $ServerListFile = "E:\OS_Patching_Validation\PatchingServers.txt",
    $SQLServerInstance = "localhost",   
    $DataBaseName = "AdminDB",
    $DataBaseTableName ="Get_Temp_BP_sqlservices"
)
#---------------------------------------------------------[Initialisations]--------------------------------------------------------

#Set Error Action to Silently Continue
$ErrorActionPreference = "Stop"

$ErrorLogFolder = "E:\OS_Patching_Validation\ErrorLogs\$Date"
if (-not (Test-Path -Path $ErrorLogFolder -PathType Container)) {
    New-Item -Path $ErrorLogFolder -ItemType Directory -Force | Out-Null
}

# Define the path for the error log file
$ErrorLogFile = "$ErrorLogFolder\sqlservices_bp_Log.txt"
#----------------------------------------------------------[Declarations]----------------------------------------------------------
Import-module -Name sqlps -Force
$SQLServicesData = @()
#-----------------------------------------------------------[Functions]------------------------------------------------------------
function Get-SQLServices {
    param (
        $ComputerName = $env:COMPUTERNAME
    )    
    Get-WmiObject win32_service -computername $computername |
    Select-Object Name,StartMode,State |
    Where-Object {
        ($_.Name -like "SQLAGENT*" -or $_.Name -like "*SQL*") `
    }
}
#-----------------------------------------------------------[Execution]------------------------------------------------------------
try {
  Write-Output -InputObject "Getting list of servers..."
    $SQLServers = Get-Content -Path $ServerListFile
    foreach ($SQLServer in $SQLServers) {
    try {
      Write-Output -InputObject "Getting list of SQL services from $SQLServer"
        $SQLServicesData = Get-SQLServices -ComputerName $SQLServer
            foreach ($SQLServiceData in $SQLServicesData) {     
              try{   
                    $Name = $SQLServiceData.Name
                    $Status = $SQLServiceData.State
                    $StartMode=$SQLServiceData.startMode
                    Write-OutPut -InputObject "Updating SQL service $Name information into database for SQL server $SQLServer"
                    $SQLQuery = New-Object System.Text.StringBuilder 
                    [void]$SQLQuery.AppendLine("INSERT INTO $DataBaseTableName(ServerName,Name,StartMode, Status)")
                    [void]$SQLQuery.AppendLine("VALUES ")  
                    #[void]$SQLQuery.AppendLine("('"+$SQLServer+"',"+"'"+"$Name"+"',"+"'"+"$StartMode"+"'"+"'"+"$Status"+"')")
                    $sqlRowData = "'{0}','{1}','{2}','{3}'" -f $SQLServer,$Name,$StartMode,$Status
                    [void]$SQLQuery.AppendLine("("+ $sqlRowData +")")
                    $FinalQuery = $SQLQuery.ToString().Trim()        
                    Write-Output -InputObject "Quary = $FinalQuery"
                    Invoke-Sqlcmd -ServerInstance $SQLServerInstance -Database $DataBaseName -Query $FinalQuery
                    #[void]$SQLQuery.Clear()
                }
                catch 
                {
                     "$(Get-Date) $SQLServiceData - aFailed to SQL service information. Error: $_" |timestamp | Out-File -FilePath $ErrorLogFile  -Append
                }
            }
        }
        catch 
        {
             "$(Get-Date) $SQLServer - Failed to SQL service information. Error: $_" | Out-File -FilePath $ErrorLogFile -Append 
        }      
    }       
}
catch {
     "$(Get-Date) Failed to SQL service information. Error: $_" | Out-File  -FilePath $ErrorLogFile -Append

}