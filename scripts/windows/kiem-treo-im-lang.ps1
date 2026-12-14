# Cài đè qua lại nhiều lần bằng tham số của trình cập nhật. Lần nào quá 60 giây thì chụp màn hình và ngăn xếp của trình cài.
param([Parameter(Mandatory)][string]$Qa)
$Proof = Join-Path $Qa 'minh-chung'; New-Item -ItemType Directory -Path $Proof | Out-Null
$Cdb = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\Debuggers\x86\cdb.exe','C:\Program Files (x86)\Windows Kits\10\Debuggers\x64\cdb.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
Write-Host "cdb: $Cdb"
$Het = (Get-Date).AddMinutes(11); $N = 0; $Treo = 0; $Lau = 0
Start-Process (Join-Path $Qa 'Veo_0.3.41_x64-setup.exe') -ArgumentList '/S' -Wait
while ((Get-Date) -lt $Het -and $Treo -lt 2) {
  # 0.3.42 cài im lặng, 0.3.43 cài đúng tham số của nút Cập nhật ngay: có cửa sổ và tự mở lại Vèo.
  $N++; $Ban = if ($N % 2) { '0.3.42' } else { '0.3.43' }; $Co = if ($N % 2) { '/S /UPDATE' } else { '/P /UPDATE /R /ARGS' }
  # Đi từ 0.3.42 lên 0.3.43, rồi gỡ về 0.3.41 để lần sau vẫn là nâng bản.
  if ($N -gt 1 -and $N % 2) { Start-Process (Join-Path $env:LOCALAPPDATA 'Vèo\uninstall.exe') -ArgumentList '/S' -Wait; Start-Sleep 2; Start-Process (Join-Path $Qa 'Veo_0.3.41_x64-setup.exe') -ArgumentList '/S' -Wait }
  $T = Get-Date; $P = Start-Process (Join-Path $Qa "Veo_$($Ban)_x64-setup.exe") -ArgumentList $Co.Split(' ') -PassThru
  $Ok = $P.WaitForExit(60000); $Giay = [math]::Round(((Get-Date) - $T).TotalSeconds, 1); if ($Giay -gt $Lau) { $Lau = $Giay }
  Write-Host "LAN $N $Ban $Co xong=$Ok giay=$Giay"
  if ($Ok -and $Ban -eq '0.3.43') {
    Start-Sleep -Seconds 2; $V = Get-Process msx-phong-dung -ErrorAction SilentlyContinue
    $So = (Get-Item (Join-Path $env:LOCALAPPDATA 'Vèo\msx-phong-dung.exe')).VersionInfo.ProductVersion
    Write-Host "SAU $N ban=$So tu-mo=$([bool]$V) ma=$($P.ExitCode)"
    $V | ForEach-Object { cmd /c "taskkill /PID $($_.Id) /T /F" | Out-Null }; Start-Sleep -Seconds 2
  }
  if (!$Ok) {
    $Treo++; & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'soi-treo.ps1') -Thu $Proof -Ten "treo-$N"
    Get-Process | Sort-Object CPU -Descending | Select-Object -First 25 Id,ProcessName,CPU | Format-Table | Out-File -Encoding utf8 (Join-Path $Proof "treo-$N-may.txt")
    if ($Cdb) {
      $D = Start-Process $Cdb.FullName -ArgumentList '-pv','-p',$P.Id,'-c','"~*kb 40;lm;q"' -RedirectStandardOutput (Join-Path $Proof "treo-$N-ngan-xep.txt") -PassThru
      if (!$D.WaitForExit(90000)) { $D.Kill() }
    }
    if ($P.WaitForExit(180000)) { Write-Host "LAN $N tự thoát sau $([int]((Get-Date) - $T).TotalSeconds) giây" } else { $P.Kill($true) }
  }
}
Write-Host "TONG $N lan, treo $Treo, lau nhat $Lau giay"
