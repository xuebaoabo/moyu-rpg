param(
    [string]$GodotPath = "godot"
)

$ErrorActionPreference = "Stop"

if (Test-Path -LiteralPath $GodotPath) {
    $godotExecutable = (Resolve-Path -LiteralPath $GodotPath).Path
}
else {
    $godotCommand = Get-Command $GodotPath -ErrorAction SilentlyContinue
    if ($null -eq $godotCommand) {
        Write-Error "Godot executable not found: $GodotPath"
        exit 2
    }
    $godotExecutable = $godotCommand.Source
}

$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$godotArguments = @(
    "--headless",
    "--path",
    $projectRoot,
    "--script",
    "res://tests/test_runner.gd"
)

& $godotExecutable @godotArguments
exit $LASTEXITCODE
