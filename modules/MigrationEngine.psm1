function Start-Migration {
    param(
        $Config
    )

    Import-Module ./modules/ConfigManager.psm1 -Force
    Import-Module ./modules/ValidationEngine.psm1 -Force

    Write-Host "DEBUG: Number of repositories in config: $($Config.Repositories.Count)"

    # Validate Azure DevOps PAT
    if (-not (Test-AzureDevOpsPAT -PAT $Config.AzurePAT -Org $Config.ADOOrg)) {
        Write-Host "💥 Migration aborted due to invalid Azure DevOps PAT." -ForegroundColor Red
        return 1
    }

    # Authenticate with GitHub
    Connect-GitHub -GitHubPAT $Config.GitHubPAT

    $dryRun = $Config.DryRun
    $timedDryRun = $Config.TimedDryRun
    $parallelism = $Config.parallelism

    if ($dryRun) {
        Write-Host "🟡 DRY RUN MODE ENABLED! Simulating migration for all repositories." -ForegroundColor Yellow
        Start-MigrationSequential -Config $Config -DryRun:$true -TimedDryRun:$false
        return
    }

    if ($timedDryRun) {
        Write-Host ""
        Write-Host "🕒 TIMED DRY RUN MODE ENABLED! Running sequential real migrations for timing estimation." -ForegroundColor Yellow
        Start-MigrationSequential -Config $Config -DryRun:$false -TimedDryRun:$true
        return
    }

    if ($parallelism) {
        Write-Host "🚀 PARALLEL MIGRATION MODE ENABLED!"
        Start-MigrationParallel -Config $Config -DryRun:$false -TimedDryRun:$false
    } else {
        Write-Host "🚀 SEQUENTIAL MIGRATION MODE ENABLED!"
        Start-MigrationSequential -Config $Config -DryRun:$false -TimedDryRun:$false
    }
}

function Start-MigrationSequential {
    param(
        $Config,
        [switch]$DryRun,
        [switch]$TimedDryRun
    )

    Write-Host "`n🚀 Starting sequential repository migrations..."
    $results = @()

    foreach ($repo in $Config.Repositories) {
        $results += Invoke-RepositoryMigration -Repository $repo -Config $Config -DryRun:$DryRun -TimedDryRun:$TimedDryRun
    }

    Show-MigrationSummary -Results $results
}

function Start-MigrationParallel {
    param(
        $Config,
        [switch]$DryRun,
        [switch]$TimedDryRun
    )

    Write-Host "`n🚀 Starting parallel repository migrations..."
    $results = $Config.Repositories | ForEach-Object -Parallel {
        Import-Module ./modules/ConfigManager.psm1 -Force
        Import-Module ./modules/ValidationEngine.psm1 -Force
        Import-Module ./modules/MigrationEngine.psm1 -Force
        Invoke-RepositoryMigration -Repository $_ -Config $using:Config -DryRun:$using:DryRun -TimedDryRun:$using:TimedDryRun
    } -ThrottleLimit 4

    Show-MigrationSummary -Results $results
}

function Connect-GitHub {
    param(
        [string]$GitHubPAT
    )
    try {
        echo $GitHubPAT | gh auth login --with-token
        Write-Host "✅ Authenticated with GitHub successfully." -ForegroundColor Green
        return $true
    } catch {
        Write-Host "❌ Failed to authenticate with GitHub." -ForegroundColor Red
        Write-Host "🔎 Error: $($_.Exception.Message)" -ForegroundColor DarkRed
        return $false
    }
}

function Invoke-RepositoryMigration {
    param(
        $Repository,
        $Config,
        [switch]$DryRun,
        [switch]$TimedDryRun
    )

    $startTime = Get-Date
    $summary = Initialize-Summary -Repository $Repository -StartTime $startTime

    # Validate project and repository existence
    if (-not (Test-AzureDevOpsProject -PAT $Config.AzurePAT -Org $Config.ADOOrg -Project $Repository.ado.project)) {
        return Update-Summary -Summary $summary -Status "Failed" -Reason "Project not found" -StartTime $startTime
    }
    if (-not (Test-AzureDevOpsRepo -PAT $Config.AzurePAT -Org $Config.ADOOrg -Project $Repository.ado.project -Repo $Repository.ado.repo)) {
        return Update-Summary -Summary $summary -Status "Failed" -Reason "Repo not found" -StartTime $startTime
    }

    if ($DryRun -and -not $TimedDryRun) {
        Write-Host "🔍 Dry-run mode: Simulating migration for $($Repository.ado.project)/$($Repository.ado.repo)."
        return Update-Summary -Summary $summary -Status "DryRun" -Reason "Simulated" -StartTime $startTime
    }

    # TimedDryRun or real migration
    $result = Invoke-RepositoryMigrationTask -Repository $Repository -Config $Config -Summary $summary -TimedDryRun:$TimedDryRun
    if ($TimedDryRun) {
        $result.reason = "Timed dry run"
    }
    return $result
}

function Initialize-Summary {
    param(
        [hashtable]$Repository,
        [datetime]$StartTime
    )

    return @{
        name = "$($Repository.ado.project)/$($Repository.ado.repo)"
        status = ""
        reason = ""
        startTime = $StartTime.ToString('HH:mm:ss')
        endTime = ""
        duration = ""
    }
}

function Update-Summary {
    param(
        [hashtable]$Summary,
        [string]$Status,
        [string]$Reason,
        [datetime]$StartTime
    )

    $endTime = Get-Date
    $Summary.status = $Status
    $Summary.reason = $Reason
    $Summary.endTime = $endTime.ToString('HH:mm:ss')
    $Summary.duration = "$([math]::Round(($endTime - $StartTime).TotalSeconds, 2)) sec"
    return $Summary
}

function Invoke-RepositoryMigrationTask {
    param(
        $Repository,
        $Config,
        [hashtable]$Summary,
        [switch]$TimedDryRun
    )

    $startTime = Get-Date
    $bashCommand = @"
export ADO_PAT='$($Config.AzurePAT)'
export GH_PAT='$($Config.GitHubPAT)'
gh ado2gh migrate-repo \
  --ado-org '$($Config.ADOOrg)' \
  --ado-team-project '$($Repository.ado.project)' \
  --ado-repo '$($Repository.ado.repo)' \
  --github-org '$($Config.GitHubOrg)' \
  --github-repo '$($Repository.github.repo)' \
  --verbose
"@
    $output = bash -c $bashCommand
    $outputText = $output -join " "

    $status = ""
    $reason = ""
    if ($outputText -match "already contains.*repository.*No operation will be performed") {
        $status = "Skipped"
        $reason = "Already exists"
    } elseif ($outputText -match "State: SUCCEEDED|Migration completed") {
        $status = "Success"
        $reason = "Migrated"
    } else {
        $status = "Failed"
        $reason = "Migration failed"
    }

    $endTime = Get-Date
    $durationSec = [math]::Round(($endTime - $startTime).TotalSeconds, 2)

    $Summary.status = $status
    $Summary.reason = $reason
    $Summary.endTime = $endTime.ToString('HH:mm:ss')
    $Summary.duration = "$durationSec sec"
    return $Summary
}

function Show-MigrationSummary {
    param([array]$Results)

    Write-Host "`n📊 DETAILED MIGRATION SUMMARY"
    Write-Host "Repo".PadRight(40) + "Status".PadRight(10) + "Reason".PadRight(20) + "Start".PadRight(10) + "End".PadRight(10) + "Duration"
    Write-Host ("-"*100)
    foreach ($r in $Results) {
        Write-Host "$($r.name.PadRight(40))$($r.status.PadRight(10))$($r.reason.PadRight(20))$($r.startTime.PadRight(10))$($r.endTime.PadRight(10))$($r.duration.PadRight(12))"
    }

    $successful = ($Results | Where-Object { $_.status -eq "Success" }).Count
    $failed = ($Results | Where-Object { $_.status -eq "Failed" }).Count
    $skipped = ($Results | Where-Object { $_.status -eq "Skipped" }).Count
    $total = $Results.Count

    Write-Host "`nSummary:"
    Write-Host "✅ Successful: $successful/$total" -ForegroundColor Green
    Write-Host "⏭️  Skipped:    $skipped/$total" -ForegroundColor Yellow
    Write-Host "❌ Failed:     $failed/$total" -ForegroundColor Red

    return $failed -eq 0
}

Export-ModuleMember -Function @(
    'Start-Migration',
    'Connect-GitHub',
    'Start-MigrationSequential',
    'Start-MigrationParallel',
    'Invoke-RepositoryMigration',
    'Show-MigrationSummary'
)