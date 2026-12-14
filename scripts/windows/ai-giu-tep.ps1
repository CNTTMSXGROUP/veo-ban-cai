# Hỏi Windows chương trình nào đang giữ tệp chạy của Vèo ngay sau khi cài, bằng đúng bộ lệnh trình cài dùng.
param([Parameter(Mandatory)][string]$Qa)
$ErrorActionPreference = 'Stop'
$Proof = Join-Path $Qa 'minh-chung'; New-Item -ItemType Directory -Path $Proof | Out-Null
Start-Transcript (Join-Path $Proof 'nhat-ky.txt') | Out-Null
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
$Exe = Join-Path $env:LOCALAPPDATA 'Vèo\msx-phong-dung.exe'
function Ban { if (Test-Path $Exe) { (Get-Item $Exe).VersionInfo.ProductVersion } else { 'khong-co' } }
function Canh($Nhan, $Giay) {
  $T = [Diagnostics.Stopwatch]::StartNew(); $Thay = [ordered]@{}; $Lan = 0
  while ($T.Elapsed.TotalSeconds -lt $Giay) {
    $Lan++
    foreach ($X in [RM]::Hoi($Exe, $false)) {
      $Luc = [math]::Round($T.Elapsed.TotalSeconds, 2)
      if (!$Thay.Contains($X)) {
        $Id = if ($X -match 'pid=(\d+)') { $Matches[1] } else { 0 }
        $Pr = Get-CimInstance Win32_Process -Filter "ProcessId=$Id" -ErrorAction SilentlyContinue
        $Thay[$X] = @{ Dau = $Luc; Cuoi = $Luc; Them = "$($Pr.Name) | $($Pr.CommandLine)" }
      } else { $Thay[$X].Cuoi = $Luc }
    }
    Start-Sleep -Milliseconds 40
  }
  foreach ($K in $Thay.Keys) { Write-Host "GIU $Nhan tu=$($Thay[$K].Dau) den=$($Thay[$K].Cuoi) $K => $($Thay[$K].Them)" }
  Write-Host "CANH $Nhan hoi=$Lan thay=$($Thay.Count)"
}
# Tự kiểm: chính tiến trình này phải bị nhận ra là đang giữ tệp chạy của nó.
$Toi = (Get-Process -Id $PID).Path; $Tu = [RM]::Hoi($Toi, $false); Write-Host "TU KIEM $($Tu -join ' ; ')"
if (!($Tu -match "pid=$PID ")) { throw 'Phép hỏi không nhận ra chính nó.' }
$Het = (Get-Date).AddMinutes(13); $N = 0; $Gap = 0; $Hong = 0
while ((Get-Date) -lt $Het) {
  $N++; Start-Process (Join-Path $Qa 'Veo_0.3.41_x64-setup.exe') -ArgumentList '/S' -Wait
  $Ex = (Get-Process explorer -ErrorAction SilentlyContinue).Id -join ','
  $T = [Diagnostics.Stopwatch]::StartNew(); $Da = $false
  while ($T.Elapsed.TotalSeconds -lt 3 -and !$Da) {
    # Hỏi rồi đóng ngay trong cùng một phiên, đúng thứ tự trình cài làm.
    $X = [RM]::Hoi($Exe, $true)
    if ($X) {
      $Da = $true; $Gap++; $Luc = [math]::Round($T.Elapsed.TotalSeconds, 2); if ("$X" -notmatch 'DONG ma=0') { $Hong++ }
      $T2 = [Diagnostics.Stopwatch]::StartNew(); $Trong = $null; $SoBan = 0
      while ($T2.Elapsed.TotalSeconds -lt 15) { if ([RM]::Hoi($Exe, $false)) { $SoBan++; $Trong = $null } elseif ($null -eq $Trong) { $Trong = [math]::Round($T2.Elapsed.TotalSeconds, 2) }; Start-Sleep -Milliseconds 40 }
      $Ex2 = (Get-Process explorer -ErrorAction SilentlyContinue).Id -join ','
      Write-Host "GAP LAN=$N luc=$Luc $($X -join ' ; ') | con-ban=$SoBan trong-tu=$Trong explorer=$Ex>$Ex2"
    } else { Start-Sleep -Milliseconds 20 }
  }
  Start-Process (Join-Path $env:LOCALAPPDATA 'Vèo\uninstall.exe') -ArgumentList '/S' -Wait; Start-Sleep 2
}
Write-Host "TONG $N lan, gap $Gap, dong hong $Hong"
Stop-Transcript | Out-Null
