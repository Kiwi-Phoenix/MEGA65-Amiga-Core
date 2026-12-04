param(
    [string]$VivadoBin = 'C:\AMDDesignTools\2026.1\Vivado\bin',
    [string]$BuildDirectory = (Join-Path $env:TEMP ('aexp-fdd-wiring-' + [guid]::NewGuid())),
    [string]$WrapperPath = (Join-Path $PSScriptRoot '..\RTL\vhdl\Amiga_M65.vhd')
)
$ErrorActionPreference = 'Stop'
$wrapper = (Get-Content -Raw -LiteralPath $WrapperPath) -replace '(?m)--.*$', ''
$checks = @{
    'physical mask input' = 'fdd_phys_mask\s*:\s*in\s+std_logic_vector'
    'physical mask input record' = 'ip\.fdd_phys_mask\s*<=\s*fdd_phys_mask\s*;'
    'physical mask Minimig mapping' = 'fdd_phys_mask\s*=>\s*ip\.fdd_phys_mask'
    'Paula tap Minimig mapping' = 'fdd_dtap\s*=>\s*op\.fdd_dtap'
    'Paula tap output' = 'fdd_dtap\s*<=\s*op\.fdd_dtap\s*;'
}
foreach ($check in $checks.GetEnumerator()) {
    if ($wrapper -notmatch $check.Value) { throw "Missing $($check.Key)" }
}

$rtl = Join-Path $PSScriptRoot '..\RTL\verilog'
New-Item -ItemType Directory -Path $BuildDirectory -Force | Out-Null
Push-Location $BuildDirectory
try {
    & (Join-Path $VivadoBin 'xvlog.bat') --sv --relax `
        (Join-Path $rtl 'paula_floppy_fifo.v') (Join-Path $rtl 'paula_floppy.v') `
        (Join-Path $PSScriptRoot 'amiga_fdd_wiring_tb.sv')
    if ($LASTEXITCODE -ne 0) { throw 'Paula test analysis failed' }
    & (Join-Path $VivadoBin 'xelab.bat') --relax amiga_fdd_wiring_tb -s amiga_fdd_wiring
    if ($LASTEXITCODE -ne 0) { throw 'Paula test elaboration failed' }
    & (Join-Path $VivadoBin 'xsim.bat') amiga_fdd_wiring -runall -log amiga_fdd_wiring.log
    if ($LASTEXITCODE -ne 0 -or
        -not (Select-String -Path amiga_fdd_wiring.log -SimpleMatch 'PASS: physical and simulated write-protect selection' -Quiet)) {
        throw "Paula test did not reach PASS; see $BuildDirectory\amiga_fdd_wiring.log"
    }
}
finally {
    Pop-Location
}
