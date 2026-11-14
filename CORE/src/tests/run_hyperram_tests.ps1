param(
    [string]$VivadoBin = 'C:\AMDDesignTools\2026.1\Vivado\bin',
    [string]$BuildDirectory = (Join-Path $env:TEMP ('aexp-hyperram-' + [guid]::NewGuid()))
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
New-Item -ItemType Directory -Path $BuildDirectory -Force | Out-Null
Push-Location $BuildDirectory
try {
    Copy-Item -LiteralPath (Join-Path $repo 'CORE\src\RTL\rom\splash.mem') -Destination $BuildDirectory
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
    $mappingSources = @(
        'CORE\src\RTL\verilog\gary.v',
        'CORE\src\RTL\verilog\minimig_bankmapper.v',
        'CORE\src\RTL\verilog\minimig_sram_bridge.v',
        'CORE\src\tests\minimig_bank_mapping_tb.sv'
    ) | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvlog.bat') --sv --relax @mappingSources
    if ($LASTEXITCODE -ne 0) { throw 'Minimig memory mapping analysis failed' }
    & (Join-Path $VivadoBin 'xelab.bat') minimig_bank_mapping_tb -s minimig_bank_mapping
    if ($LASTEXITCODE -ne 0) { throw 'Minimig memory mapping elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') minimig_bank_mapping -runall -log minimig_bank_mapping.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path minimig_bank_mapping.log -SimpleMatch 'PASS: real Gary/bankmapper/SRAM bridge' -Quiet)) {
        throw 'Minimig memory mapping simulation did not reach PASS'
    }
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
