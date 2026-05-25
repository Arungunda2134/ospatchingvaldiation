# Define variables
$ServerListFile = "E:\OS_Patching_Validation\PatchingServers.txt"  # Path to the text file containing server names
$SQLServerInstance = "localhost"  # SQL Server instance where the results will be saved
$DatabaseName = "admindb"  # Database where the results table will be created
$TableName = "Get_Temp_AP_AAG_status"  # Name of the table to store database status

# Get the current date
$Date = Get-Date -Format "yyyyMMdd"

# Create a folder with the current date if it doesn't exist
$ErrorLogFolder = "E:\OS_Patching_Validation\ErrorLogs\$Date"
if (-not (Test-Path -Path $ErrorLogFolder -PathType Container)) {
    New-Item -Path $ErrorLogFolder -ItemType Directory -Force | Out-Null
}

# Define the path for the error log file
$ErrorLogFile = "$ErrorLogFolder\AGLog_AP.txt"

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
        # SQL query to get database mirroring status
        $Query = @"
        SELECT
            ServerName,
            ISNULL(state, 'null') AS state,
            ISNULL(ip_address, 'null') AS ip_address,
            ISNULL(AG_Name, 'null') AS AG_Name,
            ISNULL(Listener, 'null') AS Listener,
            ISNULL(active_node, 'null') AS active_node,
            ISNULL(passive_node, 'null') AS passive_node,
            ISNULL(role_desc, 'null') AS role_desc
        FROM 
        (
            SELECT
                @@SERVERNAME AS ServerName,
                lip.state_desc AS state,
                ip_address,
                CONVERT(varchar(60), AGC.name) AS AG_Name,
                ISNULL(l.dns_name, @@SERVERNAME) + ':' + CAST(port AS varchar(8)) AS Listener,
                CASE
                    WHEN role = 1 THEN replica_server_name
                    ELSE (SELECT replica_server_name FROM sys.dm_hadr_availability_replica_cluster_states RCS
                        INNER JOIN sys.dm_hadr_availability_replica_states AS ARS ON ARS.replica_id = RCS.replica_id WHERE role = 1)
                END AS active_node,
                CASE
                    WHEN role = 2 THEN replica_server_name
                    ELSE (SELECT TOP 1 replica_server_name FROM sys.dm_hadr_availability_replica_cluster_states RCS
                        INNER JOIN sys.dm_hadr_availability_replica_states AS ARS ON ARS.replica_id = RCS.replica_id WHERE role = 2)
                END AS passive_node,
                ARS.role_desc
            FROM
                sys.availability_groups_cluster AS AGC
                INNER JOIN sys.dm_hadr_availability_replica_cluster_states AS RCS ON RCS.group_id = AGC.group_id
                INNER JOIN sys.dm_hadr_availability_replica_states AS ARS ON ARS.replica_id = RCS.replica_id
                LEFT OUTER JOIN sys.availability_group_listeners l ON l.group_id = ARS.group_id
                LEFT OUTER JOIN sys.availability_group_listener_ip_addresses lip ON lip.listener_id = l.listener_id
                OUTER APPLY (SELECT * FROM sys.dm_hadr_cluster) AS hadrc
            WHERE
                replica_server_name = SERVERPROPERTY('ServerName')
        ) AS a
"@

        # Execute SQL query on the server
        $DataArray = @(Invoke-Sqlcmd -ServerInstance $Server -Query $Query -ErrorAction Stop)

        # Insert the data into the central table
        foreach ($Data in $DataArray) {
            $InsertQuery = "INSERT INTO $DatabaseName.dbo.$TableName (ServerName, state, ip_address, AG_Name, Listener, active_node, passive_node, role_desc) VALUES ('$($Data.ServerName)', '$($Data.state)', '$($Data.ip_address)', '$($Data.AG_Name)', '$($Data.Listener)', '$($Data.active_node)', '$($Data.passive_node)', '$($Data.role_desc)')"
            Execute-SqlCommand -Query $InsertQuery -ConnectionString "Data Source=$SQLServerInstance;Integrated Security=SSPI;Initial Catalog=$DatabaseName"
        }
    } catch {
        # Log error to text file
        $ErrorMessage = "Error occurred while processing server ${Server}: $_"
        $ErrorMessage | Out-File -FilePath $ErrorLogFile -Append
        Write-Host $ErrorMessage
    }
}
