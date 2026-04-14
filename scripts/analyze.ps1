param([switch]$ShowConfig)

Import-Module ./modules/AnalysisEngine.psm1 -Force

try {
    Start-RepositoryAnalysis -ShowConfig:$ShowConfig
} catch {
    Write-Host "💥 Analysis failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}