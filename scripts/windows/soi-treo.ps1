# Chụp cả màn hình, cửa sổ và tiến trình của Vèo khi trình cài bị treo.
param([Parameter(Mandatory)][string]$Thu, [Parameter(Mandatory)][string]$Ten)
Add-Type -AssemblyName System.Windows.Forms; Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient; Add-Type -AssemblyName UIAutomationTypes
$S = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$I = [System.Drawing.Bitmap]::new($S.Width, $S.Height); $G = [System.Drawing.Graphics]::FromImage($I)
$G.CopyFromScreen(0, 0, 0, 0, $I.Size); $I.Save((Join-Path $Thu "$Ten.png")); $G.Dispose(); $I.Dispose()
$Out = Join-Path $Thu "$Ten.txt"
Get-CimInstance Win32_Process | Where-Object { "$($_.ExecutablePath) $($_.Name) $($_.CommandLine)" -match 'V.o|veo|phong-dung|ffmpeg|whisper' } |
  Select-Object CreationDate,ProcessId,ParentProcessId,Name,CommandLine | Format-List | Out-File -Encoding utf8 $Out
$Root = [System.Windows.Automation.AutomationElement]::RootElement
foreach ($W in $Root.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
  "CUA SO $($W.Current.ProcessId) $($W.Current.ClassName) $($W.Current.Name)" | Add-Content -Encoding utf8 $Out
  if ($W.Current.ClassName -eq '#32770' -or $W.Current.Name -match 'cài|Cài|Vèo') {
    $W.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition) | Select-Object -First 60 |
      ForEach-Object { "  $($_.Current.ControlType.ProgrammaticName) $($_.Current.Name)" } | Add-Content -Encoding utf8 $Out
  }
}
