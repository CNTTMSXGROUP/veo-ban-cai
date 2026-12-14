# So trình cài 0.3.44 đã phát hành (cu) với bản chờ tệp rảnh (moi). Ca "dung-san" tự dựng đúng cảnh lỗi, ca "lap" cài đè nhiều lần.
param([Parameter(Mandatory)][string]$Qa, [Parameter(Mandatory)][ValidateSet('dung-san','lap','thoat')][string]$Ca)
$ErrorActionPreference = 'Stop'
$Proof = Join-Path $Qa 'minh-chung'; New-Item -ItemType Directory -Path $Proof | Out-Null
Add-Type -TypeDefinition @'
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class RM {
  [StructLayout(LayoutKind.Sequential)] struct UP { public int Pid; public System.Runtime.InteropServices.ComTypes.FILETIME T; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct PI { public UP P;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string App;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string Svc;
    public int Type; public uint Status; public uint Session; [MarshalAs(UnmanagedType.Bool)] public bool Restart; }
  [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] static extern int RmStartSession(out uint h, int f, StringBuilder k);
  [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] static extern int RmRegisterResources(uint h, uint n, string[] f, uint a, IntPtr p, uint s, IntPtr v);
  [DllImport("rstrtmgr.dll")] static extern int RmGetList(uint h, out uint need, ref uint n, [In, Out] PI[] p, ref uint why);
  [DllImport("rstrtmgr.dll")] static extern int RmShutdown(uint h, uint f, IntPtr cb);
  [DllImport("rstrtmgr.dll")] static extern int RmEndSession(uint h);
  // Trả về danh sách chương trình; dong=true thì thử đóng như trình cài.
  public static string[] Hoi(string tep, bool dong) {
    var r = new List<string>(); uint h; int e = RmStartSession(out h, 0, new StringBuilder(64)); if (e != 0) return new[] { "LOI mo phien " + e };
    try {
      e = RmRegisterResources(h, 1, new[] { tep }, 0, IntPtr.Zero, 0, IntPtr.Zero); if (e != 0) return new[] { "LOI dang ky " + e };
      uint need = 0, n = 0, why = 0; e = RmGetList(h, out need, ref n, null, ref why);
      if (e == 0) return r.ToArray(); if (e != 234) return new[] { "LOI danh sach " + e };
      n = need + 4; var p = new PI[n]; e = RmGetList(h, out need, ref n, p, ref why);
      if (e != 0) r.Add("LOI danh sach lan hai " + e);
      for (int i = 0; i < n && e == 0; i++) r.Add("pid=" + p[i].P.Pid + " ten=" + p[i].App + " dichvu=" + p[i].Svc + " loai=" + p[i].Type + " phien=" + p[i].Session + " lydo=" + why);
      if (dong) r.Add("DONG ma=" + RmShutdown(h, 1, IntPtr.Zero));
      return r.ToArray();
    } finally { RmEndSession(h); }
  }
}
'@

$Dir = Join-Path $env:LOCALAPPDATA 'Vèo'; $Exe = Join-Path $Dir 'msx-phong-dung.exe'
$Bo = @{ cu = 'KHONG-DUNG'; moi = 'Veo_0.3.44_x64-setup.exe' }
$Co = @{ im = @('/S','/UPDATE'); nut = @('/P','/UPDATE','/R','/ARGS') }
function Ban { if (Test-Path -LiteralPath $Exe) { (Get-Item -LiteralPath $Exe).VersionInfo.ProductVersion } else { 'khong-co' } }
# Đợi tiến trình mất hẳn, ghi lại nếu nó nấn ná.
function Doi-Het($V, $Nhan, $Ghi) {
  $T = [Diagnostics.Stopwatch]::StartNew(); $Soi = ''
  while ($T.Elapsed.TotalSeconds -lt 60) {
    $X = Get-Process -Id $V.Id -ErrorAction SilentlyContinue; if (!$X) { break }
    if (!$Soi -and $T.Elapsed.TotalSeconds -gt 2) { $Soi = "luong=$($X.Threads.Count) tay-nam=$($X.HandleCount) da-thoat=$($X.HasExited) con=[$((Get-CimInstance Win32_Process -Filter "ParentProcessId=$($V.Id)").Name -join ',')]" }
    Start-Sleep -Milliseconds 50
  }
  $G = [math]::Round($T.Elapsed.TotalSeconds, 2); if ($G -gt 1.5) { Write-Host "NAN NA $Nhan giay=$G $Soi | $Ghi" }; $G
}
function Tat-Veo { Get-Process msx-phong-dung -ErrorAction SilentlyContinue | ForEach-Object { $R = cmd /c "taskkill /PID $($_.Id) /T /F 2>&1"; $null = Doi-Het $_ 'taskkill' ($R -join ' / ') } }
function Mo-Ghi { try { $F = [IO.File]::Open($Exe, 'Open', 'ReadWrite', 'ReadWrite,Delete'); $F.Close(); 'ghi-duoc' } catch { $_.Exception.InnerException.Message } }
function Ve-Cu {
  for ($I = 1; $I -le 4; $I++) {
    Tat-Veo; Start-Sleep 1
    $Ghi = @("truoc=$(Ban)"); $Go = Join-Path $Dir 'uninstall.exe'
    if (Test-Path -LiteralPath $Go) {
      $Ghi += "ai-giu=[$([RM]::Hoi($Exe, $false) -join ';')] tep=[$(Mo-Ghi)]"
      $T = [Diagnostics.Stopwatch]::StartNew(); $P = Start-Process $Go -ArgumentList '/S' -PassThru -Wait
      $Ghi += "go-ma=$($P.ExitCode) giay=$([math]::Round($T.Elapsed.TotalSeconds,1)) con=$(Ban)"; Start-Sleep 2
      if (Test-Path -LiteralPath $Exe) { $Ghi += "sau-go=$(Ban) ai-giu=[$([RM]::Hoi($Exe, $false) -join ';')] tep=[$(Mo-Ghi)] veo=$((Get-Process msx-phong-dung -ErrorAction SilentlyContinue).Id -join ',')" }
    }
    $T = [Diagnostics.Stopwatch]::StartNew(); $P = Start-Process (Join-Path $Qa 'Veo_0.3.43_x64-setup.exe') -ArgumentList '/S' -PassThru -Wait
    $Ghi += "cai-cu-ma=$($P.ExitCode) giay=$([math]::Round($T.Elapsed.TotalSeconds,1)) ban=$(Ban)"
    if ((Ban) -eq '0.3.43') { break }
    Write-Host "VE CU HONG lan=$I $($Ghi -join ' | ') ai-giu=[$([RM]::Hoi($Exe, $false) -join ';')]"
  }
  if ((Ban) -ne '0.3.43') { throw "Không về được 0.3.43, đang là $(Ban)" }
  if (!(Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe; Start-Sleep 5 }
}
function Cai($Loai, $Kieu, $Ten) {
  $Ex = (Get-Process explorer -ErrorAction SilentlyContinue).Id -join ','
  $T = [Diagnostics.Stopwatch]::StartNew(); $P = Start-Process (Join-Path $Qa $Bo[$Loai]) -ArgumentList $Co[$Kieu] -PassThru; $null = $P.Handle
  $Ok = $P.WaitForExit(90000); $Giay = [math]::Round($T.Elapsed.TotalSeconds, 1)
  if (!$Ok) { & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'soi-treo.ps1') -Thu $Proof -Ten $Ten; $P.Kill($true); Start-Sleep 1 }
  $Ma = if ($Ok) { $P.ExitCode } else { 'dung-cho' }
  if ($Kieu -eq 'nut' -and $Ok) { Start-Sleep 2 }
  $Ex2 = (Get-Process explorer -ErrorAction SilentlyContinue).Id -join ','
  [pscustomobject]@{ Ma = $Ma; Giay = $Giay; Ban = Ban; Mo = [bool](Get-Process msx-phong-dung -ErrorAction SilentlyContinue); Explorer = ($Ex -eq $Ex2) }
}
# Tiến trình riêng mở tệp rồi giữ một lúc. Đường dẫn mạng nội bộ thì Windows (System) là bên giữ.
Set-Content -Encoding utf8 (Join-Path $Qa 'giu.ps1') @'
param($Tep, $Ms, $Dau, $Cuoi)
$F = [IO.File]::Open($Tep, 'Open', 'Read', 'Read'); Set-Content $Dau 1
Start-Sleep -Milliseconds $Ms; $F.Close(); Set-Content $Cuoi 1
'@
function Giu($Tep, $Ms) {
  $Dau = Join-Path $Qa "dau-$(New-Guid)"; $Cuoi = Join-Path $Qa "cuoi-$(New-Guid)"
  $P = Start-Process pwsh -ArgumentList '-NoProfile','-File',(Join-Path $Qa 'giu.ps1'),"`"$Tep`"",$Ms,$Dau,$Cuoi -WindowStyle Hidden -PassThru
  $T = [Diagnostics.Stopwatch]::StartNew(); while (!(Test-Path $Dau)) { if ($T.Elapsed.TotalSeconds -gt 20) { throw 'Không giữ được tệp.' }; Start-Sleep -Milliseconds 20 }
  [pscustomobject]@{ P = $P; Cuoi = $Cuoi }
}
$Het = (Get-Date).AddMinutes(8)
if ($Ca -eq 'thoat') {
  # Như nút Cập nhật ngay: Vèo đang chạy gọi trình cài rồi tự tắt ngay. Lần lượt để Vèo mở 3 và 12 giây.
  $N = 0; $Hong = 0
  while ((Get-Date) -lt $Het) {
    foreach ($Cho in 3, 12) { foreach ($Loai in @('moi')) {
      $N++; Ve-Cu; $V = Start-Process $Exe -PassThru; $null = $V.Handle; Start-Sleep $Cho
      $T = [Diagnostics.Stopwatch]::StartNew(); $P = Start-Process (Join-Path $Qa $Bo[$Loai]) -ArgumentList $Co['nut'] -PassThru; $null = $P.Handle
      Stop-Process -Id $V.Id -Force -ErrorAction SilentlyContinue; $Nan = Doi-Het $V "thoat-$N-$Loai" ''
      $Ok = $P.WaitForExit(75000); $Giay = [math]::Round($T.Elapsed.TotalSeconds, 1)
      if (!$Ok) { & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'soi-treo.ps1') -Thu $Proof -Ten "thoat-$N-$Loai"; $P.Kill($true) }
      Start-Sleep 2; $Mo = [bool](Get-Process msx-phong-dung -ErrorAction SilentlyContinue); $Dat = $Ok -and $P.ExitCode -eq 0 -and (Ban) -eq '0.3.44' -and $Mo
      if (!$Dat) { $Hong++ }; Write-Host "THOAT $N trinh=$Loai mo=$($Cho)s dat=$Dat ma=$(if ($Ok) { $P.ExitCode } else { 'dung-cho' }) giay=$Giay nan-na=$Nan ban=$(Ban) tu-mo=$Mo"
    } }
  }
  Tat-Veo; Write-Host "XONG BAI hong=$Hong/$N"; exit [int]($Hong -gt 0)
}
if ($Ca -eq 'dung-san') {
  $Hong = 0
  New-SmbShare -Name veoqa -Path $env:LOCALAPPDATA -FullAccess Everyone -LeasingMode None | Out-Null
  $Mang = '\\localhost\veoqa\Vèo\msx-phong-dung.exe'
  Ve-Cu
  foreach ($X in @(@('chuong-trinh',$Exe), @('windows',$Mang))) { $G = Giu $X[1] 2500; Write-Host "AI GIU $($X[0]): $([RM]::Hoi($Exe, $false) -join ' ; ')"; $G.P.WaitForExit(); Start-Sleep -Milliseconds 300; Write-Host "  sau khi tha: $([RM]::Hoi($Exe, $false) -join ' ; ')" }
  foreach ($Kieu in 'nut','im') { foreach ($Loai in @('moi')) {
    foreach ($C in @(@('khong-ai-giu',$null,0), @('chuong-trinh-ngan',$Exe,3500), @('windows-ngan',$Mang,3500), @('chuong-trinh-lau',$Exe,20000))) {
      Ve-Cu; $G = $null; if ($C[1]) { $G = Giu $C[1] $C[2] }
      $R = Cai $Loai $Kieu "$Kieu-$Loai-$($C[0])"; $Song = '-'
      if ($G) { $null = $G.P.WaitForExit(25000); $Song = Test-Path $G.Cuoi }
      if ("$($R.Ma)" -ne "0" -or $R.Ban -ne "0.3.44") { $Hong++ }; Write-Host "CA $($C[0]) kieu=$Kieu trinh=$Loai ma=$($R.Ma) giay=$($R.Giay) ban=$($R.Ban) tu-mo=$($R.Mo) explorer-con=$($R.Explorer) ben-giu-con=$Song"
    }
    # Vèo đang mở thật: phải được đóng rồi cập nhật.
    Ve-Cu; $V = Start-Process $Exe -PassThru; Start-Sleep 10; $Truoc = !$V.HasExited
    if ($Kieu -eq 'nut' -and $Loai -eq 'moi') { Start-Process pwsh -WindowStyle Hidden -ArgumentList '-NoProfile','-Command',"Start-Sleep 12; & '$PSScriptRoot\soi-treo.ps1' -Thu '$Proof' -Ten dang-cho" }
    $R = Cai $Loai $Kieu "$Kieu-$Loai-veo-dang-mo"
    if ("$($R.Ma)" -ne "0" -or $R.Ban -ne "0.3.44") { $Hong++ }; Write-Host "CA veo-dang-mo kieu=$Kieu trinh=$Loai dang-mo=$Truoc da-dong=$($V.HasExited) ma=$($R.Ma) giay=$($R.Giay) ban=$($R.Ban) tu-mo=$($R.Mo) explorer-con=$($R.Explorer)"
  } }
} else {
  $N = 0
  while ((Get-Date) -lt $Het) {
    foreach ($X in @(@('cu','im'), @('moi','im'), @('moi','nut'), @('cu','nut'))) {
      $N++; Ve-Cu; $R = Cai $X[0] $X[1] "lap-$N-$($X[0])-$($X[1])"
      $Dat = $R.Ma -eq 0 -and $R.Ban -eq '0.3.44' -and $R.Explorer -and ($X[1] -eq 'im' -or $R.Mo)
      Write-Host "LAP $N trinh=$($X[0]) kieu=$($X[1]) dat=$Dat ma=$($R.Ma) giay=$($R.Giay) ban=$($R.Ban) tu-mo=$($R.Mo) explorer-con=$($R.Explorer)"
    }
  }
}
Tat-Veo
Write-Host "XONG BAI hong=$Hong"; exit [int]($Hong -gt 0)