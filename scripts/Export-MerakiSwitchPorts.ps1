<#
.SYNOPSIS
  Export all switch ports in a Meraki network (name, enabled, type, VLAN, allowed VLANs, link negotiation, PoE)
  to CSV using the Meraki Dashboard API v1. Use it for the as-built cabling/port table.

.NOTES
  API key: Organization → Settings → enable API access; then My profile → API keys.
  Pass the key via environment variable MERAKI_API_KEY. Never commit it.

.EXAMPLE
  $env:MERAKI_API_KEY = '<key>'
  .\Export-MerakiSwitchPorts.ps1 -NetworkId L_123456789012345678 -OutCsv .\site-switchports.csv
#>
param(
    [Parameter(Mandatory)] [string] $NetworkId,
    [string] $OutCsv = '.\switchports.csv'
)
$key = $env:MERAKI_API_KEY
if (-not $key) { throw 'Set $env:MERAKI_API_KEY first.' }
$headers = @{ Authorization = "Bearer $key"; Accept = 'application/json' }
$base = 'https://api.meraki.com/api/v1'

$switches = Invoke-RestMethod -Uri "$base/networks/$NetworkId/devices" -Headers $headers |
    Where-Object { $_.model -like 'MS*' }

$rows = foreach ($sw in $switches) {
    Start-Sleep -Milliseconds 250   # stay under the API rate limit
    $ports = Invoke-RestMethod -Uri "$base/devices/$($sw.serial)/switch/ports" -Headers $headers
    foreach ($p in $ports) {
        [pscustomobject]@{
            Switch       = $sw.name
            Serial       = $sw.serial
            Port         = $p.portId
            Name         = $p.name
            Enabled      = $p.enabled
            Type         = $p.type
            Vlan         = $p.vlan
            VoiceVlan    = $p.voiceVlan
            AllowedVlans = $p.allowedVlans
            PoE          = $p.poeEnabled
            LinkNegotiation = $p.linkNegotiation
            Tags         = ($p.tags -join ';')
        }
    }
}
$rows | Export-Csv $OutCsv -NoTypeInformation
"Exported $($rows.Count) ports from $($switches.Count) switches to $OutCsv"
