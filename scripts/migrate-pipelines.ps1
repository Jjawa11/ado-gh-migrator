param(
    [switch]$DryRun,
    [switch]$Migrate,
    [switch]$ShowConfig
)

Import-Module ./modules/PipelineEngine.psm1 -Force

$exitCode = Start-PipelineMigration -DryRun:$DryRun -Migrate:$Migrate -ShowConfig:$ShowConfig
exit $exitCode