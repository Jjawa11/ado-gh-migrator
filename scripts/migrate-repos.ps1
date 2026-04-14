param(
    [switch]$ShowConfig,
    [string]$RepositoriesFile = "config/repositories.yml"
)

Import-Module ./modules/ConfigManager.psm1 -Force
Import-Module ./modules/MigrationEngine.psm1 -Force

# Use the parameter for the repositories file
$config = Read-MigrationConfiguration -ConfigFile "config/config.yml" -RepositoriesFile $RepositoriesFile -ShowSummary "True"

Write-Host "DEBUG: parallelism flag is $($config.parallelism)"

try {
    $exitCode = Start-Migration -Config $config
}
catch {
    Write-Host "💥 Migration failed: $($_.Exception.Message)" -ForegroundColor Red
}

exit $exitCode