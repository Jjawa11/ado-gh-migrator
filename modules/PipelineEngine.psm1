function Start-PipelineMigration {
    param(
        [string]$ConfigFile = "config/repositories.yml",
        [switch]$DryRun,
        [switch]$Migrate,
        [switch]$ShowConfig
    )
    
    Import-Module ./modules/ConfigManager.psm1 -Force
    
    # Load config
    if ($ShowConfig) {
        $config = Read-MigrationConfiguration -RepositoriesFile $ConfigFile -ShowSummary
    } else {
        $config = Read-MigrationConfiguration -RepositoriesFile $ConfigFile
    }
    
    # Auth GitHub
    echo $config.GitHubPAT | gh auth login --with-token
    
    # Process each repo
    $results = @()
    foreach ($repo in $config.Repositories) {
        if (-not $repo.pipeline_id) {
            $results += "Skipped - No pipeline_id"
            continue
        }
        
        $pipelineExists = Test-Pipeline -Config $config -Project $repo.ado.project -PipelineId $repo.pipeline_id
        if (-not $pipelineExists) {
            $results += "Failed - Pipeline not found"
            continue
        }
        
        $success = Run-Migration -Config $config -Repo $repo -DryRun:$DryRun -Migrate:$Migrate
        if ($success) {
            $results += "Success"
        } else {
            $results += "Failed"
        }
    }
    
    # Summary
    $failed = ($results | Where-Object { $_ -like "*Failed*" }).Count
    Write-Host "`n📊 Results: $($results.Count) total, $failed failed"
    
    if ($failed -eq 0) {
        return 0
    } else {
        return 1
    }
}

function Test-Pipeline {
    param($Config, $Project, $PipelineId)
    
    $headers = @{ Authorization = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$($Config.AzurePAT)")) }
    $uri = "$($Config.ADOInstanceUrl)/$($Config.ADOOrg)/$Project/_apis/pipelines?api-version=6.0"
    
    try {
        $pipelines = (Invoke-RestMethod -Uri $uri -Headers $headers).value
        $found = $pipelines | Where-Object { $_.id -eq [int]$PipelineId }
        
        if ($found) {
            Write-Host "✅ Pipeline $PipelineId`: $($found.name)"
            return $true
        } else {
            Write-Host "❌ Pipeline $PipelineId not found"
            Write-Host "Available: $($pipelines.id -join ', ')"
            return $false
        }
    } catch {
        Write-Host "❌ Pipeline check failed: $($_.Exception.Message)"
        return $false
    }
}

function Run-Migration {
    param($Config, $Repo, [switch]$DryRun, [switch]$Migrate)
    
    $action = if ($DryRun) { "dry-run" } else { "migrate" }
    Write-Host "🚀 $action pipeline $($Repo.pipeline_id) -> $($Repo.github.repo)"
    
    # Create temp directory
    $outputDir = "tmp/$($Repo.pipeline_id)"
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    
    # Build the command
    $args = @(
        "actions-importer", $action, "azure-devops", "pipeline",
        "--pipeline-id", $Repo.pipeline_id,
        "--azure-devops-organization", $Config.ADOOrg,
        "--azure-devops-project", $Repo.ado.project,
        "--azure-devops-access-token", $Config.AzurePAT,
        "--github-access-token", $Config.GitHubPAT,
        "--output-dir", $outputDir
    )
    
    if (-not $DryRun) {
        $args += @("--target-url", "https://github.com/$($Config.GitHubOrg)/$($Repo.github.repo)")
    }
    
    Write-Host "📋 Running: gh $($args -join ' ')" -ForegroundColor Blue
    
    try {
        # Use Start-Process for better control
        $process = Start-Process -FilePath "gh" -ArgumentList $args -Wait -PassThru -NoNewWindow
        $success = ($process.ExitCode -eq 0)
        
        if ($success) {
            Write-Host "✅ Success"
        } else {
            Write-Host "❌ Failed (exit code: $($process.ExitCode))"
        }
        return $success
    } catch {
        Write-Host "❌ Command failed: $($_.Exception.Message)"
        return $false
    }
}

Export-ModuleMember -Function @('Start-PipelineMigration')