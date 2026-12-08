$ErrorActionPreference = 'Stop'
$compiler = 'C:/ti/ccs2050/ccs/tools/compiler/ti-cgt-c2000_25.11.0.LTS'
$cl2000 = Join-Path $compiler 'bin/cl2000.exe'
$driverlib = 'C:/ti/c2000/C2000Ware_26_00_00_00/C2000Ware_26_00_00_00/driverlib/f2838x/driverlib'
$driverLibrary = Join-Path $driverlib 'ccs/Debug/driverlib.lib'
$cpu1 = Join-Path (Split-Path $PSScriptRoot -Parent) 'CPU1'
$output = Join-Path $cpu1 'CPU1_RAM'
$scratch = Join-Path $env:TEMP ('peets-cpu1-ram-' + [guid]::NewGuid().ToString('N'))

$common = @(
    '-v28', '-ml', '-mt', '--cla_support=cla2', '--float_support=fpu64',
    '--idiv_support=idiv0', '--tmu_support=tmu0', '--vcu_support=vcrc',
    '-Ooff', '--abi=eabi', '--define=CPU1', '--define=DEBUG',
    '--gen_func_subsections=on', '--diag_suppress=10063', '--diag_warning=225',
    '--diag_wrap=off', '--display_error_number'
)
$compile = @(
    '--compile_only', "--obj_directory=$scratch", "--include_path=$cpu1",
    "--include_path=$driverlib", "--include_path=$compiler/include"
)
$link = @(
    '-z', "-m$scratch/CPU1.map", '--heap_size=0x200', '--stack_size=0x100',
    '--warn_sections', "-i$compiler/lib", "-i$compiler/include", '--reread_libs',
    '--define=RAM', '--entry_point=code_start', '--rom_model', '-o', "$scratch/CPU1.out"
)

$sourceDirs = Join-Path $cpu1 'device_not_editable'
$sourceDirs = @($sourceDirs, (Join-Path $cpu1 'source_editable'))
$sources = Get-ChildItem -LiteralPath $sourceDirs -File |
    Where-Object Extension -in '.c', '.cc', '.cpp', '.asm' |
    Sort-Object FullName

New-Item -ItemType Directory -Path $scratch | Out-Null
try {
    $objects = foreach ($source in $sources) {
        Write-Host "Compiling $($source.Name)"
        & $cl2000 @common @compile $source.FullName | Out-Host
        if ($LASTEXITCODE -ne 0) {
            exit $LASTEXITCODE
        }
        Join-Path $scratch ($source.BaseName + '.obj')
    }

    Write-Host 'Linking CPU1_RAM'
    & $cl2000 @common @link @objects (Join-Path $cpu1 '2838x_RAM_lnk_cpu1.cmd') $driverLibrary '-llibc.a'
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
    New-Item -ItemType Directory -Path $output -Force | Out-Null
    Copy-Item -LiteralPath "$scratch/CPU1.out", "$scratch/CPU1.map" -Destination $output
    Write-Host "Built $output\CPU1.out"
} finally {
    Get-ChildItem -LiteralPath $scratch -File | Remove-Item
    [System.IO.Directory]::Delete($scratch)
}
