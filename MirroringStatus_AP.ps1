# Define variables
$ServerListFile = "E:\OS_Patching_Validation\PatchingServers.txt"  # Path to the text file containing server names
$SQLServerInstance = "localhost"  # SQL Server instance where the results will be saved
$DatabaseName = "admindb"  # Database where the results table will be created
$TableName = "Get_Temp_AP_MirroingStatus"  # Name of the table to store database status

# Get the current date
$Date = Get-Date -Format "yyyyMMdd"

# Create a folder with the current date if it doesn't exist
$ErrorLogFolder = "E:\OS_Patching_Validation\ErrorLogs\$Date"
if (-not (Test-Path -Path $ErrorLogFolder -PathType Container)) {
    New-Item -Path $ErrorLogFolder -ItemType Directory -Force | Out-Null
}

# Define the path for the error log file
$ErrorLogFile = "$ErrorLogFolder\MirrorDBErrorLog_AP.txt"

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
            servername,
            Databasename,
            ISNULL(database_id, 'null') AS database_id,
            ISNULL(mirroring_state, 'null') AS mirroring_state,
            ISNULL(mirroring_state_desc, 'null') AS mirroring_state_desc,
            ISNULL(mirroring_role_desc, 'null') AS mirroring_role_desc,
            ISNULL(mirroring_partner_instance, 'null') AS mirroring_partner_instance
        FROM
            (
                SELECT
                    @@SERVERNAME AS servername,
                    d.name AS Databasename,
                    CONVERT(varchar(30), m.database_id) AS database_id,
                    CONVERT(varchar(30), m.mirroring_state) AS mirroring_state,
                    m.mirroring_state_desc,
                    m.mirroring_role_desc,
                    m.mirroring_partner_instance
                FROM
                    sys.database_mirroring M
                INNER JOIN
                    SYS.DATABASES d ON m.database_id = d.database_id
                WHERE
                    m.mirroring_state_desc IS NOT NULL
            ) AS a
"@

        # Execute SQL query on the server
        $DataArray = @(Invoke-Sqlcmd -ServerInstance $Server -Query $Query -ErrorAction Stop)

        # Insert the data into the central table
        foreach ($Data in $DataArray) {
            $InsertQuery = "INSERT INTO $DatabaseName.dbo.$TableName (ServerName, DatabaseName, Database_ID, Mirroring_State, Mirroring_State_Desc, Mirroring_Role_Desc, Mirroring_Partner_Instance) VALUES ('$($Data.servername)', '$($Data.Databasename)', '$($Data.database_id)', '$($Data.mirroring_state)', '$($Data.mirroring_state_desc)', '$($Data.mirroring_role_desc)', '$($Data.mirroring_partner_instance)')"
            Execute-SqlCommand -Query $InsertQuery -ConnectionString "Data Source=$SQLServerInstance;Integrated Security=SSPI;Initial Catalog=$DatabaseName"
        }
    } catch {
        # Log error to text file
        $ErrorMessage = "Error occurred while processing server ${Server}: $_"
        $ErrorMessage | Out-File -FilePath $ErrorLogFile -Append
        Write-Host $ErrorMessage
    }
}
