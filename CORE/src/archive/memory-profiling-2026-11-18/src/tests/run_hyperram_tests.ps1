param(
    [string]$VivadoBin = 'C:\AMDDesignTools\2026.1\Vivado\bin',
    [string]$BuildDirectory = (Join-Path $env:TEMP ('aexp-hyperram-' + [guid]::NewGuid())),
    [switch]$IncludeSdram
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
        'CORE\src\RTL\vhdl\Amiga_Clk.vhd',
        'CORE\src\RTL\vhdl\memory_profile.vhd',
        'CORE\src\tests\memory_profile_tb.vhd',
        'CORE\src\tests\cache_fill_tb.vhd',
        'CORE\src\RTL\vhdl\ramctrl_hyperram.vhd',
        'CORE\src\RTL\vhdl\sdram_pkg.vhd',
        'CORE\src\RTL\vhdl\sdram_clock.vhd',
        'CORE\src\RTL\vhdl\avm_sdram_bridge.vhd',
        'CORE\src\RTL\sdram\axi_fifo_small.vhd',
        'CORE\src\RTL\sdram\sdram.vhd',
        'CORE\src\tests\sdram_sim\ram.vhd',
        'CORE\src\tests\sdram_sim\sdram_sim.vhd',
        'CORE\src\RTL\vhdl\amiga_ram_xpm.vhd',
        'CORE\src\tests\hyperram_memory_tb.vhd'
    )
    $paths = $sources | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvhdl.bat') --2008 @paths
    if ($LASTEXITCODE -ne 0) { throw 'VHDL analysis failed' }
    & (Join-Path $VivadoBin 'xvlog.bat') (Join-Path $VivadoBin '..\data\verilog\src\glbl.v')
    if ($LASTEXITCODE -ne 0) { throw 'Xilinx global simulation model analysis failed' }
    & (Join-Path $VivadoBin 'xelab.bat') -mt 4 memory_profile_tb -s memory_profile
    if ($LASTEXITCODE -ne 0) { throw 'Memory profile elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') memory_profile -runall -log memory_profile.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path memory_profile.log -SimpleMatch 'PASS: memory profile' -Quiet)) {
        throw 'Memory profile simulation did not reach PASS'
    }
    $agnusSources = @(Get-ChildItem -LiteralPath (Join-Path $repo 'CORE\src\RTL\verilog') -Filter 'agnus*.v' |
        ForEach-Object FullName)
    & (Join-Path $VivadoBin 'xvlog.bat') --relax @agnusSources
    if ($LASTEXITCODE -ne 0) { throw 'Agnus owner test analysis failed' }
    & (Join-Path $VivadoBin 'xvlog.bat') --sv (Join-Path $repo 'CORE\src\tests\agnus_dma_owner_tb.sv')
    if ($LASTEXITCODE -ne 0) { throw 'Agnus owner testbench analysis failed' }
    & (Join-Path $VivadoBin 'xelab.bat') -mt 4 agnus_dma_owner_tb -s agnus_dma_owner
    if ($LASTEXITCODE -ne 0) { throw 'Agnus owner test elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') agnus_dma_owner -runall -log agnus_dma_owner.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path agnus_dma_owner.log -SimpleMatch 'PASS: Agnus selected-owner' -Quiet)) {
        throw 'Agnus owner simulation did not reach PASS'
    }
    & (Join-Path $VivadoBin 'xelab.bat') -mt 4 cache_fill_tb -s cache_fill
    if ($LASTEXITCODE -ne 0) { throw 'Cache fill test elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') cache_fill -runall -log cache_fill.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path cache_fill.log -SimpleMatch 'PASS: different-set hit under fill' -Quiet)) {
        throw 'Cache fill simulation did not reach PASS'
    }
    & (Join-Path $VivadoBin 'xelab.bat') -mt 4 cache_dma_stride_tb -s cache_dma_stride
    if ($LASTEXITCODE -ne 0) { throw 'DMA stride test elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') cache_dma_stride -runall -log cache_dma_stride.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path cache_dma_stride.log -SimpleMatch 'PASS: captured DMA stride' -Quiet)) {
        throw 'DMA stride simulation did not reach PASS'
    }
    $mappingSources = @(
        'CORE\src\RTL\verilog\gary.v',
        'CORE\src\RTL\verilog\minimig_bankmapper.v',
        'CORE\src\RTL\verilog\minimig_sram_bridge.v',
        'CORE\src\tests\minimig_bank_mapping_tb.sv'
    ) | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvlog.bat') --sv --relax @mappingSources
    if ($LASTEXITCODE -ne 0) { throw 'Minimig memory mapping analysis failed' }
    & (Join-Path $VivadoBin 'xelab.bat') -mt 4 minimig_bank_mapping_tb -s minimig_bank_mapping
    if ($LASTEXITCODE -ne 0) { throw 'Minimig memory mapping elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') minimig_bank_mapping -runall -log minimig_bank_mapping.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path minimig_bank_mapping.log -SimpleMatch 'PASS: real Gary/bankmapper/SRAM bridge' -Quiet)) {
        throw 'Minimig memory mapping simulation did not reach PASS'
    }
    if ($IncludeSdram) {
        foreach ($top in @('sdram_memory_tb', 'sdram_memory_bypass_tb',
                          'sdram_memory_fast_data_tb', 'sdram_memory_bypass_fast_data_tb')) {
            & (Join-Path $VivadoBin 'xelab.bat') -mt 4 -L xpm -L unisims_ver $top glbl -s $top
            if ($LASTEXITCODE -ne 0) { throw "SDRAM elaboration failed ($top)" }
            & (Join-Path $VivadoBin 'xsim.bat') $top -runall -log "$top.log"
            if ($LASTEXITCODE -ne 0 -or
                -not (Select-String -Path "$top.log" -SimpleMatch 'PASS: SDRAM pin-level model' -Quiet)) {
                throw "SDRAM simulation did not reach PASS ($top)"
            }
        }
    }
    foreach ($bypass in @('false', 'true')) {
        $snapshot = 'hyperram_' + $bypass
        $top = if ($bypass -eq 'true') { 'hyperram_memory_bypass_tb' } else { 'hyperram_memory_tb' }
        & (Join-Path $VivadoBin 'xelab.bat') -mt 4 -L xpm $top glbl -s $snapshot
        if ($LASTEXITCODE -ne 0) { throw "Elaboration failed ($bypass)" }
        & (Join-Path $VivadoBin 'xsim.bat') $snapshot -runall -log "$snapshot.log"
        if ($LASTEXITCODE -ne 0) { throw "Simulation failed ($bypass)" }
        if (-not (Select-String -Path "$snapshot.log" -SimpleMatch 'PASS: HyperRAM mapping' -Quiet)) {
            throw "Simulation did not reach PASS ($bypass)"
        }
    }
    & (Join-Path $VivadoBin 'vivado.bat') -mode batch -nojournal -log owner_capture_helper.log `
        -source (Join-Path $PSScriptRoot 'capture_memory_owner_test.tcl')
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path owner_capture_helper.log -SimpleMatch 'PASS: owner capture comparisons' -Quiet)) {
        throw 'Owner capture helper test did not reach PASS'
    }
    Write-Host "Memory profile, cache, mapping and selected backend regressions passed. Simulator outputs: $BuildDirectory"
}
finally {
    Pop-Location
}
