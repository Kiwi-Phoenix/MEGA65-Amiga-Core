param(
    [string]$VivadoBin = 'C:\AMDDesignTools\2026.1\Vivado\bin',
    [string]$BuildDirectory = (Join-Path $env:TEMP ('aexp-hyperram-' + [guid]::NewGuid()))
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
New-Item -ItemType Directory -Path $BuildDirectory -Force | Out-Null
Push-Location $BuildDirectory
try {
    $sources = @(
        'M2M\QNICE\vhdl\tools.vhd',
        'M2M\vhdl\av_pipeline\video_modes_pkg.vhd',
        'CORE\vhdl\globals.vhd',
        'M2M\vhdl\memory\axi_fifo.vhd',
        'M2M\vhdl\memory\avm_fifo.vhd',
        'M2M\vhdl\memory\avm_arbit.vhd',
        'CORE\src\RTL\vhdl\Amiga_ROM.vhd',
        'CORE\src\RTL\vhdl\chip_ram_cache3.vhd',
        'CORE\src\RTL\vhdl\ramctrl_hyperram.vhd',
        'CORE\src\RTL\vhdl\amiga_ram_xpm.vhd',
        'CORE\src\tests\hyperram_memory_tb.vhd'
    )
    $paths = $sources | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvhdl.bat') --2008 @paths
    if ($LASTEXITCODE -ne 0) { throw 'VHDL analysis failed' }
    & (Join-Path $VivadoBin 'xvlog.bat') (Join-Path $VivadoBin '..\data\verilog\src\glbl.v')
    if ($LASTEXITCODE -ne 0) { throw 'Xilinx global simulation model analysis failed' }
    foreach ($bypass in @('false', 'true')) {
        $snapshot = 'hyperram_' + $bypass
        $top = if ($bypass -eq 'true') { 'hyperram_memory_bypass_tb' } else { 'hyperram_memory_tb' }
        & (Join-Path $VivadoBin 'xelab.bat') -L xpm $top glbl -s $snapshot
        if ($LASTEXITCODE -ne 0) { throw "Elaboration failed ($bypass)" }
        & (Join-Path $VivadoBin 'xsim.bat') $snapshot -runall -log "$snapshot.log"
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed ($bypass)" }
        if (-not (Select-String -Path "$snapshot.log" -SimpleMatch 'PASS: HyperRAM mapping' -Quiet)) {
            throw "Simulation did not reach PASS ($bypass)"
        }
    }
    Write-Host "Both HyperRAM regressions passed. Simulator outputs: $BuildDirectory"
}
finally {
    Pop-Location
}
