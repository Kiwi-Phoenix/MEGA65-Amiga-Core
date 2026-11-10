param(
    [string]$VivadoBin = 'C:\AMDDesignTools\2026.1\Vivado\bin',
    [string]$BuildDirectory = (Join-Path $env:TEMP ('aexp-cpu-' + [guid]::NewGuid()))
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
New-Item -ItemType Directory -Path $BuildDirectory -Force | Out-Null
Push-Location $BuildDirectory
try {
    foreach ($name in @('microrom.mem', 'nanorom.mem')) {
        Copy-Item -LiteralPath (Join-Path $repo "CORE\src\RTL\fx68k\$name") -Destination $BuildDirectory
    }
    $vhdl = @(
        'CORE\src\RTL\tg68k\TG68K_Pack.vhd',
        'CORE\src\RTL\tg68k\TG68K_ALU.vhd',
        'CORE\src\RTL\tg68k\TG68K_MMU030.vhd',
        'CORE\src\RTL\tg68k\TG68KdotC_Kernel.vhd',
        'CORE\src\RTL\vhdl\Amiga_Clk.vhd'
    ) | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvhdl.bat') --2008 @vhdl
    if ($LASTEXITCODE -ne 0) { throw 'CPU VHDL analysis failed' }
    $verilog = @(
        'CORE\src\RTL\fx68k\fx68k.sv',
        'CORE\src\RTL\fx68k\fx68kAlu.sv',
        'CORE\src\RTL\fx68k\uaddrPla.sv',
        'CORE\src\RTL\verilog\memory_router.v',
        'CORE\src\RTL\verilog\cpu_cycles.v',
        'CORE\src\RTL\verilog\cpu_wrapper.v',
        'CORE\src\tests\cpu_wrapper_boot_tb.sv'
    ) | ForEach-Object { Join-Path $repo $_ }
    & (Join-Path $VivadoBin 'xvlog.bat') --sv --relax `
        -i (Join-Path $repo 'CORE\src\RTL\tg68k') @verilog
    if ($LASTEXITCODE -ne 0) { throw 'CPU Verilog analysis failed' }
    foreach ($top in @('cpu_wrapper_boot_tb', 'cpu_wrapper_stall_boot_tb')) {
        & (Join-Path $VivadoBin 'xelab.bat') --relax $top -s $top
        if ($LASTEXITCODE -ne 0) { throw "CPU elaboration failed ($top)" }
        & (Join-Path $VivadoBin 'xsim.bat') $top -runall -log "$top.log"
        if ($LASTEXITCODE -ne 0) { throw "CPU simulation failed ($top)" }
        if (-not (Select-String -Path "$top.log" -SimpleMatch 'PASS: real fx68k boots' -Quiet)) {
            throw "CPU simulation did not reach PASS ($top)"
        }
    }
    Write-Host "CPU boot regression passed. Simulator outputs: $BuildDirectory"
}
finally {
    Pop-Location
}
