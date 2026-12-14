#requires -Version 7.0
param([string]$Godot = $env:GODOT_EXE)
$ErrorActionPreference = 'Stop'
if (!$Godot) {
    $Godot = "$HOME\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$build = Join-Path $PSScriptRoot 'build'
$check = Join-Path $PSScriptRoot 'tools/verify_edition.gd'
$editions = @(
    @{ Name='whitebox'; Preset='Windows Desktop'; Path='基地白盒.exe' }
    @{ Name='public_release'; Preset='Windows Release'; Path='发布版/逃出地下工厂.exe' }
)
$staging = Join-Path $build ('.staging-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging | Out-Null
Write-Host "Checking both editions in $staging"
function Invoke-EditionCheck([string]$label, [string[]]$arguments, [string]$marker='') {
    $log = Join-Path $staging "$label.log"
    & $Godot --headless @arguments *> $log
    $code = $LASTEXITCODE
    $errors = Select-String -LiteralPath $log -Pattern '(SCRIPT ERROR|ERROR|FATAL):'
    if ($code -ne 0 -or $errors -or ($marker -and !(Select-String -SimpleMatch -LiteralPath $log -Pattern $marker -Quiet))) {
        $errors | Select-Object -First 5 | Out-Host
        throw "Failed $label (exit $code). See $log"
    }
    Write-Host "OK $label"
}

# Run from an empty directory to prevent res:// from falling back to source files.
Push-Location -LiteralPath $staging
try {
    Invoke-EditionCheck 'import' @('--path',$PSScriptRoot,'--import')
    foreach ($edition in $editions) {
        $name = $edition.Name
        $edition.File = Join-Path $staging "$name.exe"
        $edition.Target = Join-Path $build $edition.Path
        $edition.Backup = Join-Path $staging "$name.old"
        Invoke-EditionCheck "export-$name" @('--path',$PSScriptRoot,'--export-release',$edition.Preset,$edition.File)
        Invoke-EditionCheck "verify-$name" @('--main-pack',$edition.File,'--script',$check,'--quit-after','300','--',$name) "EDITION_OK $name"
        $edition.Hash = (Get-FileHash -LiteralPath $edition.File).Hash
    }
} finally {
    Pop-Location
}

foreach ($edition in $editions) {
    [IO.Directory]::CreateDirectory((Split-Path -Parent $edition.Target)) | Out-Null
    $running = Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($edition.Target)) -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq $edition.Target }
    foreach ($process in $running) {
        if ($edition.Name -ne 'whitebox' -or !$process.CloseMainWindow() -or !$process.WaitForExit(15000)) {
            throw "Still running: $($edition.Target). Both verified files are in $staging"
        }
    }
}
$installed = @()
try {
    foreach ($edition in $editions) {
        if ([IO.File]::Exists($edition.Target)) {
            [IO.File]::Replace($edition.File,$edition.Target,$edition.Backup)
        } else {
            [IO.File]::Move($edition.File,$edition.Target)
        }
        $installed += $edition
        if ((Get-FileHash -LiteralPath $edition.Target).Hash -ne $edition.Hash) {
            throw "Hash mismatch: $($edition.Target)"
        }
    }
} catch {
    foreach ($edition in $installed) {
        [IO.File]::Move($edition.Target,$edition.File)
        if ([IO.File]::Exists($edition.Backup)) {
            [IO.File]::Move($edition.Backup,$edition.Target)
        }
    }
    throw
}
foreach ($edition in $editions) {
    if ([IO.File]::Exists($edition.Backup)) { Remove-Item -LiteralPath $edition.Backup }
    Write-Host "$($edition.Hash)  $($edition.Target)"
}
Get-ChildItem -LiteralPath $staging -File -Filter '*.log' | Remove-Item
[IO.Directory]::Delete($staging)
