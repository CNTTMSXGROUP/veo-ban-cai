# Cài 0.3.42 đè 0.3.41 ở chế độ im lặng, chụp lại nếu quá 60 giây.
param([Parameter(Mandatory)][string]$Qa)
$Proof = Join-Path $Qa 'minh-chung'; New-Item -ItemType Directory -Path $Proof | Out-Null
foreach ($X in @('0.3.41', '/S'), @('0.3.42', '/S /UPDATE')) {
  $T = Get-Date; $P = Start-Process (Join-Path $Qa "Veo_$($X[0])_x64-setup.exe") -ArgumentList $X[1].Split(' ') -PassThru
  $Ok = $P.WaitForExit(60000); Write-Host "$($X[0]) $($X[1]) xong=$Ok ma=$(if ($Ok) { $P.ExitCode }) giay=$([int]((Get-Date) - $T).TotalSeconds)"
  if (!$Ok) { & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'soi-treo.ps1') -Thu $Proof -Ten "treo-$($X[0])"; $P.Kill($true); exit 1 }
}
