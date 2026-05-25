# Define variables
$ServerListFile = "E:\OS_Patching_Validation\PatchingServers.txt"
$SQLServerInstance = "localhost" 
$DatabaseName = "admindb"
$TableName = "dbo.Get_Temp_BP_Logshippingstatus"

# Get the current date
$Date = Get-Date -Format "yyyyMMdd"

# Create a folder with the current date if it doesn't exist
$ErrorLogFolder = "E:\OS_Patching_Validation\ErrorLogs\$Date"
if (-not (Test-Path -Path $ErrorLogFolder -PathType Container)) {
    New-Item -Path $ErrorLogFolder -ItemType Directory -Force | Out-Null
}

# Define the path for the error log file
$ErrorLogFile = "$ErrorLogFolder\LogshippingErrorLog_BP.txt"

# Function to execute SQL command
function Execute-SqlCommand {
    param (
        [string]$Query,
        [string]$ConnectionString
    )

    try {
        $connection = New-Object System.Data.SqlClient.SqlConnection($ConnectionString)
        $command = New-Object System.Data.SqlClient.SqlCommand($Query, $connection)
        $connection.Open()
        $result = $command.ExecuteNonQuery()
        Write-Host "SQL Command Executed Successfully."
        $connection.Close()
    } catch {
        # Log error to text file
        $ErrorMessage = "Error executing SQL command: $_"
        $ErrorMessage | Out-File -FilePath $ErrorLogFile -Append
        Write-Host $ErrorMessage
    }
}

# Read server names from the file
$Servers = Get-Content -Path $ServerListFile

# Loop through each server
foreach ($Server in $Servers) {
    try {
        # SQL query to get log shipping status
        $Query = @"
        SELECT 
            @@SERVERNAME AS servername,
            ISNULL(ls.primary_server, 'null') AS primary_server,
            ISNULL(ls.primary_database, 'null') AS primary_database,
            ISNULL(CONVERT(varchar(30), lsd.restore_delay), 'null') AS restore_delay,
            ISNULL(CONVERT(varchar(30), DATEDIFF(mi, lms.last_restored_date, GETDATE())), 'null') AS time_since_last_restore,
            ISNULL(CONVERT(varchar(30), lms.last_copied_date), 'null') AS last_copied_date,
            ISNULL(CONVERT(varchar(30), lms.last_restored_date), 'null') AS last_restored_date,
            ISNULL(lms.last_copied_file, 'null') AS last_copied_file,
            ISNULL(lms.last_restored_file, 'null') AS last_restored_file,
            ISNULL(lsd.disconnect_users, 'null') AS disconnect_users,
            ISNULL(ls.backup_source_directory, 'null') AS backup_source_directory,
            ISNULL(ls.backup_destination_directory, 'null') AS backup_destination_directory,
            ISNULL(ls.monitor_server, 'null') AS monitor_server
        FROM
            msdb.dbo.log_shipping_secondary ls
        JOIN
            msdb.dbo.log_shipping_secondary_databases lsd ON lsd.secondary_id = ls.secondary_id
        JOIN
            msdb.dbo.log_shipping_monitor_secondary lms ON lms.secondary_id = lsd.secondary_id
"@

        # Execute SQL query on the server
        $DataArray = @(Invoke-Sqlcmd -ServerInstance $Server -Query $Query -ErrorAction Stop)

        # Insert the data into the central table
        foreach ($Data in $DataArray) {
            $InsertQuery = "INSERT INTO $DatabaseName.dbo.$TableName (ServerName, PrimaryServer, PrimaryDatabase, RestoreDelay, TimeSinceLastRestore, LastCopiedDate, LastRestoredDate, LastCopiedFile, LastRestoredFile, DisconnectUsers, BackupSourceDirectory, BackupDestinationDirectory, MonitorServer) VALUES ('$($Data.servername)', '$($Data.primary_server)', '$($Data.primary_database)', '$($Data.restore_delay)', '$($Data.time_since_last_restore)', '$($Data.last_copied_date)', '$($Data.last_restored_date)', '$($Data.last_copied_file)', '$($Data.last_restored_file)', '$($Data.disconnect_users)', '$($Data.backup_source_directory)', '$($Data.backup_destination_directory)', '$($Data.monitor_server)')"
            Execute-SqlCommand -Query $InsertQuery -ConnectionString "Data Source=$SQLServerInstance;Integrated Security=SSPI;Initial Catalog=$DatabaseName"
        }
    } catch {
        # Log error to text file
        $ErrorMessage = "Error occurred while processing server ${Server}: $_"
        $ErrorMessage | Out-File -FilePath $ErrorLogFile -Append
        Write-Host $ErrorMessage
    }
}
