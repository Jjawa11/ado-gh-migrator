param(
    [Parameter(Mandatory)]
    [ValidateSet('repos', 'pipelines', 'analyze', 'validate')]
    [string]$Action,
    [switch]$DryRun
)

Write-Host "🚀 ADO to GitHub Migration Tool" -ForegroundColor Cyan

switch ($Action) {
    'repos' { 
        Write-Host "📦 Migrating repositories..."
        ./scripts/migrate-repos.ps1 
    }
    'pipelines' { 
        if ($DryRun) {
            Write-Host "🧪 Testing pipeline migration..."
        } else {
            Write-Host "⚙️ Migrating pipelines..."
        }
        ./scripts/migrate-pipelines.ps1 -DryRun:$DryRun 
    }
    'analyze' { 
        Write-Host "📊 Analyzing migration results..."
        ./scripts/analyze.ps1 
    }
    'validate' {
        Write-Host "🔍 Validating configuration..."
        Import-Module ./modules/ConfigManager.psm1 -Force
        try {
            Read-MigrationConfiguration -ShowSummary
            Write-Host "✅ Configuration valid!" -ForegroundColor Green
        } catch {
            Write-Host "❌ Configuration invalid: $_" -ForegroundColor Red
            exit 1
        }
    }
}