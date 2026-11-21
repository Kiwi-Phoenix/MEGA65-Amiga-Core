param(
    [string]$VivadoBin = 'C:\AMDDesignTools\2026.1\Vivado\bin',
    [string]$BuildDirectory = (Join-Path $env:TEMP ('aexp-cia-' + [guid]::NewGuid()))
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$rtl = Join-Path $repo 'CORE\src\RTL\verilog'
New-Item -ItemType Directory -Path $BuildDirectory -Force | Out-Null
Push-Location $BuildDirectory
try {
    $sources = @(
        Get-ChildItem -Path (Join-Path $rtl '*') -File -Include 'agnus*.v', 'paula*.v', 'cia*.v', 'denise*.v', 'cart*.v'
        foreach ($name in @('gary.v', 'gayle.v', 'ide.v', 'minimig_bankmapper.v',
                            'minimig_m68k_bridge.v', 'minimig_m68k_bridge_wrapper.v',
                            'minimig_sram_bridge.v', 'minimig_sram_bridge_wrapper.v',
                            'minimig_syscontrol.v', 'rtc.v', 'userio.v', 'userio_wrapper.v')) {
            Get-Item -LiteralPath (Join-Path $rtl $name)
        }
    )
    $paths = foreach ($source in $sources) {
        if ($source.BaseName -in @('agnus_wrapper', 'paula_wrapper', 'minimig_sram_bridge_wrapper', 'cart_wrapper')) {
            # Vivado synthesis accepts these unnamed instances; XSim requires names.
            $module = $source.BaseName -replace '_wrapper$', ''
            $text = Get-Content -Raw -LiteralPath $source.FullName
            $named = $text -replace "(?m)^$module\s*\r?\n\(", "$module ${module}_sim_inst`n("
            if ($named -ceq $text) { throw "Could not name instance in $($source.Name)" }
            $path = Join-Path $BuildDirectory $source.Name
            Set-Content -NoNewline -LiteralPath $path -Value $named
            $path
        } else {
            $source.FullName
        }
    }
    & (Join-Path $VivadoBin 'xvlog.bat') --sv --relax @paths
    if ($LASTEXITCODE -ne 0) { throw 'Minimig Verilog analysis failed' }
    $vhdl = @(
        'CORE\src\pkg\Amiga_Globals_pkg.vhd',
        'CORE\src\pkg\Amiga_Debug_pkg.vhd',
        'CORE\src\RTL\verilog\bram.vhd',
        'CORE\src\RTL\vhdl\minimig_m65A.vhd'
    ) | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvhdl.bat') --2008 @vhdl
    if ($LASTEXITCODE -ne 0) { throw 'Minimig VHDL analysis failed' }
    & (Join-Path $VivadoBin 'xvlog.bat') --sv (Join-Path $PSScriptRoot 'minimig_cia_clock_tb.sv')
    if ($LASTEXITCODE -ne 0) { throw 'CIA test analysis failed' }
    & (Join-Path $VivadoBin 'xelab.bat') -mt 4 --relax minimig_cia_clock_tb -s minimig_cia_clock
    if ($LASTEXITCODE -ne 0) { throw 'CIA test elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') minimig_cia_clock -runall -log minimig_cia_clock.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path minimig_cia_clock.log -SimpleMatch 'PASS: both Minimig CIA clocks' -Quiet)) {
        throw 'CIA clock test did not reach PASS'
    }
}
finally {
    Pop-Location
}
