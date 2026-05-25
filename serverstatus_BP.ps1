Get-Content "E:\OS_Patching_Validation\PatchingServers.txt" | ForEach-Object{
$pingstatus = ""
IF (Test-Connection -BufferSize 32 -Count 1 -ComputerName $_ -Quiet) {
        $pingstatus = "Online"
} Else {
        $pingstatus = "Offline"
}

New-Object -TypeName PSObject -Property @{
      Computer = $_
      Status = $pingstatus }
} | Export-Csv E:\Serverstatus_BP.csv -NoTypeInformation -Encoding UTF8