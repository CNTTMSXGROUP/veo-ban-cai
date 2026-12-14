# Máy Windows chưa từng có Vèo: cài 0.3.43 (thiếu tệp bộ vẽ chữ), lên 0.3.44, rồi chép lời, sửa và xuất MP4.
param([Parameter(Mandatory)][string]$Qa, [Parameter(Mandatory)][ValidateSet('thay','that')][string]$CheDo)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'Chỉ dùng trên máy thử của GitHub Actions.' }
$Install = Join-Path $env:LOCALAPPDATA 'Vèo'; $AppFile = Join-Path $Install 'msx-phong-dung.exe'
$Canvas = Join-Path $Install 'worker/node_modules/@napi-rs/canvas-win32-x64-msvc'
$Proof = Join-Path $Qa 'minh-chung'; New-Item -ItemType Directory -Path $Proof | Out-Null
Add-Type -AssemblyName UIAutomationClient; Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms; Add-Type -AssemblyName System.Drawing
function Ban { if (Test-Path -LiteralPath $AppFile) { (Get-Item -LiteralPath $AppFile).VersionInfo.ProductVersion } }
function Cai([string]$Ten, [string[]]$Co) {
  $P = Start-Process (Join-Path $Qa $Ten) -ArgumentList $Co -PassThru
  if (!$P.WaitForExit(240000)) { $P.Kill($true); throw "Cài $Ten quá thời gian." }
  if ($P.ExitCode -ne 0) { throw "$Ten trả mã $($P.ExitCode)." }
}
function Mo-Dung {
  $Env = @{ DUNG_DATA = (Join-Path $Qa "du-lieu-$(New-Guid)"); DUNG_CHEP_LOI = 'may'
    DUNG_FFMPEG = (Join-Path $Install 'ffmpeg.exe'); DUNG_FFPROBE = (Join-Path $Install 'ffprobe.exe')
    DUNG_WHISPER_CLI = (Join-Path $Install 'whisper-cli.exe'); DUNG_FONTS = (Join-Path $Install 'worker/fonts') }
  $Info = [Diagnostics.ProcessStartInfo]::new((Join-Path $Install 'node.exe'))
  $Info.ArgumentList.Add((Join-Path $Install 'worker/dung-app.mjs')); $Info.WorkingDirectory = Join-Path $Install 'worker'
  $Info.RedirectStandardInput = $Info.RedirectStandardOutput = $Info.RedirectStandardError = $true
  foreach ($K in $Env.Keys) { $Info.Environment[$K] = $Env[$K] }
  $P = [Diagnostics.Process]::Start($Info); $Line = $P.StandardOutput.ReadLineAsync()
  $Ok = $Line.Wait(45000) -and $Line.Result -match '"port"'
  if (!$P.HasExited) { $P.Kill($true) }
  return $Ok
}
function Chup([string]$Ten, $App) {
  $Screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $Image = [System.Drawing.Bitmap]::new($Screen.Width, $Screen.Height); $G = [System.Drawing.Graphics]::FromImage($Image)
  $G.CopyFromScreen(0, 0, 0, 0, $Image.Size); $Image.Save((Join-Path $Proof "$Ten.png")); $G.Dispose(); $Image.Dispose()
  $App.Refresh()
  [System.Windows.Automation.AutomationElement]::FromHandle($App.MainWindowHandle).FindAll(
    [System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition) |
    ForEach-Object { $_.Current.Name } | Where-Object { $_ } | Set-Content -Encoding utf8 (Join-Path $Proof "$Ten.txt")
}
Cai 'Veo_0.3.43_x64-setup.exe' @('/S')
if ((Ban) -notmatch '^0\.3\.43') { throw 'Sai phiên bản 0.3.43.' }
$Truoc = Mo-Dung; Write-Host "0.3.43 cài mới, phần dựng mở được: $Truoc"
$App = Start-Process $AppFile -WorkingDirectory $Install -PassThru
Start-Sleep -Seconds 45; Chup '01-cai-moi-0343' $App
$TuCapNhat = $null
if ($CheDo -eq 'that') {
  # Phần dựng của 0.3.43 hỏng thì app có tự tải và tự cài 0.3.44 khi người dùng tắt app không.
  Start-Sleep -Seconds 150; Chup '02-cho-ban-moi' $App
  $null = $App.CloseMainWindow(); if (!$App.WaitForExit(60000)) { Stop-Process -Id $App.Id }
  foreach ($I in 1..60) { if ((Ban) -match '^0\.3\.44') { break }; Start-Sleep -Seconds 3 }
  $TuCapNhat = (Ban) -match '^0\.3\.44'; Write-Host "0.3.43 cài mới tự lên 0.3.44 khi tắt app: $TuCapNhat"
  Start-Sleep -Seconds 15
} else { $null = $App.CloseMainWindow(); if (!$App.WaitForExit(25000)) { Stop-Process -Id $App.Id } }
Get-Process msx-phong-dung -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 4
if (!$TuCapNhat) { Cai 'Veo_0.3.44_x64-setup.exe' @('/S') }
if ((Ban) -notmatch '^0\.3\.44') { throw 'Chưa lên 0.3.44.' }
foreach ($F in 'package.json','icudtl.dat','skia.win32-x64-msvc.node') { if (!(Test-Path -LiteralPath (Join-Path $Canvas $F))) { throw "Bộ vẽ chữ thiếu $F." } }
if (!(Mo-Dung)) { throw 'Phần dựng 0.3.44 chưa mở được.' }
$App = Start-Process $AppFile -WorkingDirectory $Install -PassThru
Start-Sleep -Seconds 40; Chup '03-len-0344' $App
$null = $App.CloseMainWindow(); if (!$App.WaitForExit(25000)) { Stop-Process -Id $App.Id }
Start-Sleep -Seconds 4
& (Join-Path $Install 'node.exe') (Join-Path $PSScriptRoot 'kiem-kho-nang-cap.mjs') 'truoc' $Install $Qa
if ($LASTEXITCODE -ne 0) { throw 'Bản 0.3.44 cài mới không chép lời, sửa hoặc xuất được.' }
@{ banCaiMoi0343MoDuoc = $Truoc; tuCapNhat = $TuCapNhat; phanDung0344 = $true; xuatMp4 = $true } | ConvertTo-Json | Tee-Object (Join-Path $Proof 'ket-qua.json')
