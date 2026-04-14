class MigrationConfig {
    # Azure DevOps Configuration
    [string]$ADOOrg
    [string]$ADOProject
    [string]$ADOInstanceUrl
    
    # GitHub Configuration
    [string]$GitHubOrg
    [string]$GitHubInstanceUrl
    
    # Settings
    [bool]$parallelism
    [bool]$DryRun
    [bool]$ValidateFirst
    [bool]$TimedDryRun
    [bool]$CreatePRs
    [string]$OutputDir
    
    # Runtime tokens (from environment)
    [string]$AzurePAT
    [string]$GitHubPAT
    
    # Repositories
    [array]$Repositories
    
    # Constructor
    MigrationConfig() {
        $this.ADOInstanceUrl = "https://dev.azure.com"
        $this.GitHubInstanceUrl = "https://github.com"
        $this.DryRun = $true
        $this.ValidateFirst = $true
        $this.CreatePRs = $false
        $this.OutputDir = "tmp"
    }
}

function Initialize-ConfigManager {
    # Install PowerShell YAML module if needed
    if (-not (Get-Module -ListAvailable -Name powershell-yaml)) {
        Write-Host "📦 Installing powershell-yaml module..." -ForegroundColor Yellow
        Install-Module -Name powershell-yaml -Force -Scope CurrentUser
    }
    Import-Module powershell-yaml -Force
}

function Read-MigrationConfiguration {
    param(
        [string]$ConfigFile = "config/config.yml",
        [string]$RepositoriesFile = "config/repositories.yml",
        [switch]$ShowSummary,  # Add this parameter
        [switch]$Quiet        # Add this for completely silent mode
    )
    
    Initialize-ConfigManager
    
    $config = [MigrationConfig]::new()
    
    # Read main configuration
    if (Test-Path $ConfigFile) {
        if (-not $Quiet) { Write-Host "📋 Reading main config from: $ConfigFile" -ForegroundColor Cyan }
        try {
            $configContent = Get-Content $ConfigFile -Raw
            $configData = ConvertFrom-Yaml $configContent
            
            # Map configuration values
            if ($configData.migration.source.azure_devops) {
                $ado = $configData.migration.source.azure_devops
                $config.ADOOrg = $ado.organization
                $config.ADOProject = $ado.project
                if ($ado.instance_url) { $config.ADOInstanceUrl = $ado.instance_url }
            }
            
            if ($configData.migration.target.github) {
                $gh = $configData.migration.target.github
                $config.GitHubOrg = $gh.organization
                if ($gh.instance_url) { $config.GitHubInstanceUrl = $gh.instance_url }
            }
            
            if ($configData.settings) {
                $settings = $configData.settings
                if ($null -ne $settings.dry_run) { $config.DryRun = $settings.dry_run }
                if ($null -ne $settings.timed_dry_run) { $config.TimedDryRun = $settings.timed_dry_run }
                if ($null -ne $settings.validate_first) { $config.ValidateFirst = $settings.validate_first }
                if ($null -ne $settings.create_pull_requests) { $config.CreatePRs = $settings.create_pull_requests }
                if ($settings.output_directory) { $config.OutputDir = $settings.output_directory }
                if ($null -ne $settings.parallelism) { $config.parallelism = $settings.parallelism }
            }
            
            if (-not $Quiet) { Write-Host "✅ Main config loaded successfully" -ForegroundColor Green }
            
        } catch {
            Write-Host "❌ Failed to read main config: $($_.Exception.Message)" -ForegroundColor Red
            throw
        }
    } else {
        if (-not $Quiet) { Write-Host "⚠️ Main config file not found: $ConfigFile" -ForegroundColor Yellow }
    }
    
    # Read repositories configuration
    if (Test-Path $RepositoriesFile) {
        if (-not $Quiet) { Write-Host "📋 Reading repositories from: $RepositoriesFile" -ForegroundColor Cyan }
        try {
            $repoContent = Get-Content $RepositoriesFile -Raw
            $repoData = ConvertFrom-Yaml $repoContent
            
            if ($repoData.repositories) {
                $config.Repositories = $repoData.repositories
                if (-not $Quiet) { Write-Host "✅ Found $($config.Repositories.Count) repositories" -ForegroundColor Green }
            }
            
            # Override GitHub org if specified in repositories file
            if ($repoData.github_organization) {
                $config.GitHubOrg = $repoData.github_organization
                if (-not $Quiet) { Write-Host "🔄 GitHub org overridden from repositories file: $($config.GitHubOrg)" -ForegroundColor Yellow }
            }
            
        } catch {
            Write-Host "❌ Failed to read repositories config: $($_.Exception.Message)" -ForegroundColor Red
            throw
        }
    } else {
        if (-not $Quiet) { Write-Host "⚠️ Repositories file not found: $RepositoriesFile" -ForegroundColor Yellow }
    }
    
    # Load environment variables
    $config.AzurePAT = $env:AZURE_DEVOPS_ACCESS_TOKEN
    $config.GitHubPAT = $env:GH_TOKEN
    
    # Fallback to environment variables for missing org values
    if (-not $config.ADOOrg) { $config.ADOOrg = $env:AZURE_DEVOPS_ORGANIZATION }
    if (-not $config.GitHubOrg) { $config.GitHubOrg = $env:GH_ORGANIZATION ?? $env:GITHUB_ORGANIZATION }
    
    # Validate required configuration
    $missing = @()
    if (-not $config.ADOOrg) { $missing += "Azure DevOps Organization" }
    if (-not $config.GitHubOrg) { $missing += "GitHub Organization" }
    if (-not $config.AzurePAT) { $missing += "Azure DevOps PAT (AZURE_DEVOPS_ACCESS_TOKEN)" }
    if (-not $config.GitHubPAT) { $missing += "GitHub PAT (GH_TOKEN)" }
    
    if ($missing.Count -gt 0) {
        Write-Host "❌ Missing required configuration:" -ForegroundColor Red
        $missing | ForEach-Object { Write-Host "   - $_" -ForegroundColor Red }
        throw "Configuration validation failed"
    }
    
    # Show summary if requested
    if ($ShowSummary) {
        Show-ConfigurationSummary -Config $config
    }
    
    return $config
}

function Show-ConfigurationSummary {
    param($Config)  # Remove type constraint to avoid class issues
    
    Write-Host "`n📊 MIGRATION CONFIGURATION SUMMARY" -ForegroundColor Cyan
    Write-Host "=" * 50
    Write-Host "🔹 Azure DevOps:"
    Write-Host "   Organization: $($Config.ADOOrg)"
    Write-Host "   Project: $($Config.ADOProject)"
    Write-Host "   Instance URL: $($Config.ADOInstanceUrl)"
    Write-Host "   PAT Length: $($Config.AzurePAT.Length) characters"
    
    Write-Host "`n🔹 GitHub:"
    Write-Host "   Organization: $($Config.GitHubOrg)"
    Write-Host "   Instance URL: $($Config.GitHubInstanceUrl)"
    Write-Host "   PAT Length: $($Config.GitHubPAT.Length) characters"
    
    Write-Host "`n🔹 Settings:"
    Write-Host "   Dry Run: $($Config.DryRun)"
    Write-Host "   Validate First: $($Config.ValidateFirst)"
    Write-Host "   Create PRs: $($Config.CreatePRs)"
    Write-Host "   Output Directory: $($Config.OutputDir)"
    
    Write-Host "`n🔹 Repositories: $($Config.Repositories.Count)"
    if ($Config.Repositories.Count -gt 0) {
        $Config.Repositories | ForEach-Object {
            $pipelineInfo = if ($_.migrate_pipeline -and $_.pipeline_id) { " (Pipeline: $($_.pipeline_id))" } else { "" }
            Write-Host "   $($_.ado.project)/$($_.ado.repo) → $($_.github.repo)$pipelineInfo"
        }
    }
    Write-Host "=" * 50
}

# ... keep Get-ConfigValue function unchanged ...

# Export functions
Export-ModuleMember -Function @(
    'Read-MigrationConfiguration',
    'Show-ConfigurationSummary', 
    'Get-ConfigValue'
)