# Builds "Map Preview.exe" in the ME5 folder. Close the preview first. Needs nothing but Windows.
$folder = Split-Path (Split-Path $PSScriptRoot)
& C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /nologo /target:winexe /optimize+ /platform:x64 "/out:$folder\Map Preview.exe" /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll "$PSScriptRoot\Dm.cs" "$PSScriptRoot\World.cs" "$PSScriptRoot\Preview.cs"
