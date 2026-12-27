# autocad-demand-load-commands.ps1 -- the commands that AutoCAD 2022 loads on demand:
# "APPLICATION<TAB>COMMAND", from the registry, which is only read. GETCNAME answers nil
# for many of them (_MTEXT, _RECTANG, _RENDER...). OpenDCL's are not AutoCAD's.
Get-ChildItem 'HKLM:\SOFTWARE\Autodesk\AutoCAD\R24.1' | ForEach-Object {
  Get-ChildItem -Path (Join-Path $_.PSPath 'Applications') -ErrorAction SilentlyContinue } | ForEach-Object {
  $app = $_.PSChildName
  if ($app -eq "OpenDCL") { return }
  $c = Get-Item -Path (Join-Path $_.PSPath 'Commands') -ErrorAction SilentlyContinue
  if ($c) { foreach ($n in $c.GetValueNames()) { "$app`t$n" } } }
