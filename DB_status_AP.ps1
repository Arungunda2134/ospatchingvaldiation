# Define variables
$ServerListFile = "E:\OS_Patching_Validation\PatchingServers.txt"  # Path to the text file containing server names
$SQLServerInstance = "LOCALHOST"  # SQL Server instance where the results will be saved
$DatabaseName = "admindb"                # Database where the results table will be created
$TableName = "Get_Temp_AP_dbstatus"                 # Name of the table to store database status

# Get the current date
$Date = Get-Date -Format "yyyyMMdd"

# Create a folder with the current date if it doesn't exist
$ErrorLogFolder = "E:\OS_Patching_Validation\ErrorLogs\$Date"
if (-not (Test-Path -Path $ErrorLogFolder -PathType Container)) {
    New-Item -Path $ErrorLogFolder -ItemType Directory -Force | Out-Null
}

# Define the path for the error log file
$ErrorLogFile = "$ErrorLogFolder\DBErrorLog_AP.txt"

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
        # Query to get database status
        $Query = "SELECT  @@servername as servername,name AS DatabaseName, state_desc AS Status FROM sys.databases"

        # Execute SQL query on the server
        $DataArray = @(Invoke-Sqlcmd -ServerInstance $Server -Query $Query -ErrorAction Stop)

        # Insert the data into the central table
        foreach ($Data in $DataArray) {
            $InsertQuery = "INSERT INTO $DatabaseName.dbo.$TableName (ServerName, DatabaseName, state_desc) VALUES ('$Server', '$($Data.DatabaseName)', '$($Data.Status)')"
            Execute-SqlCommand -Query $InsertQuery -ConnectionString "Data Source=$SQLServerInstance;Integrated Security=SSPI;Initial Catalog=$DatabaseName"
        }
    } catch {
        # Log error to text file
        $ErrorMessage = "Error occurred while processing server ${Server}: $_"
        $ErrorMessage | Out-File -FilePath $ErrorLogFile -Append
        Write-Host $ErrorMessage
    }
}
