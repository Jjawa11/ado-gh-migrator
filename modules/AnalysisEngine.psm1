function Start-RepositoryAnalysis {
    param(
        [string]$ConfigFile = "config/repositories.yml",
        [switch]$ShowConfig
    )

    Import-Module ./modules/ConfigManager.psm1 -Force

    try {
        Write-Host "📊 Repository Analysis..." -ForegroundColor Cyan
        
        # Load configuration
        if ($ShowConfig) {
            $config = Read-MigrationConfiguration -RepositoriesFile $ConfigFile -ShowSummary
        } else {
            $config = Read-MigrationConfiguration -RepositoriesFile $ConfigFile -Quiet
        }
        $dryRun = $config.DryRun
        
        $results = @()
        foreach ($repo in $config.Repositories) {
            Write-Host "`n📊 Analyzing: $($repo.ado.project)/$($repo.ado.repo) → $($repo.github.repo)"
            
            $adoUrl = "https://$([uri]::EscapeDataString($config.AzurePAT))@dev.azure.com/$($config.ADOOrg)/$($repo.ado.project)/_git/$($repo.ado.repo)"
            $ghUrl = "https://$($config.GitHubPAT)@github.com/$($config.GitHubOrg)/$($repo.github.repo).git"
            
            $adoStats = Get-RepoStats $adoUrl "ADO"
            $ghStats = Get-RepoStats $ghUrl "GitHub"
            
            $results += [PSCustomObject]@{
                Repository = "$($repo.ado.project)/$($repo.ado.repo)"
                Target = "$($config.GitHubOrg)/$($repo.github.repo)"
                ADO = $adoStats
                GitHub = $ghStats
                Match = if ($adoStats -eq $ghStats -and $adoStats -ne "Error") { "✅" } else { "❌" }
            }
        }
        
        Show-AnalysisResults -Results $results -DryRun:$dryRun
        
    } catch {
        Write-Host "`n💥 Analysis failed: $($_.Exception.Message)" -ForegroundColor Red
        throw
    }
}

function Get-RepoStats($url, $name) {
    Write-Host "  🔍 Checking $name..." -NoNewline
    $temp = "/tmp/repo-$(Get-Random)"
    
    try {
        git clone --mirror --quiet $url $temp 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Host " ❌" -ForegroundColor Red
            return "Error"
        }
        
        if (Test-Path $temp) {
            $branches = (git -C $temp for-each-ref refs/heads | Measure-Object).Count
            $commits = [int](git -C $temp rev-list --all --count 2>/dev/null)
            $sizeBytes = (Get-ChildItem -Recurse $temp | Measure-Object -Property Length -Sum).Sum
            $sizeMB = [math]::Round($sizeBytes / 1MB, 2)
            Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue
            Write-Host " ✅ $branches/$commits/$sizeMB MB" -ForegroundColor Green
            return "$branches/$commits/$sizeMB"
        }
    } catch {
        Write-Host " ❌" -ForegroundColor Red
        return "Error"
    } finally {
        if (Test-Path $temp) { Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue }
    }
    
    return "Error"
}

function Show-AnalysisResults {
    param(
    [array]$Results,
    [bool]$DryRun = $false
    )
    
    $total = $Results.Count
    $matches = ($Results | Where-Object Match -eq "✅").Count
    $errors = ($Results | Where-Object { $_.ADO -eq "Error" -or $_.GitHub -eq "Error" }).Count
    
    Write-Host "`n📊 ANALYSIS RESULTS" -ForegroundColor Cyan
    Write-Host "=" * 80
    
    foreach ($result in $Results) {
        $adoParts = $result.ADO -split '/'
        $ghParts = $result.GitHub -split '/'
        
        Write-Host "`n📁 $($result.Repository) → $($result.Target)"
        Write-Host "🌿 Branches: $($adoParts[0]) → $($ghParts[0])"
        Write-Host "📝 Commits:  $($adoParts[1]) → $($ghParts[1])"
        Write-Host "📦 Size (MB): $($adoParts[2]) → $($ghParts[2])"
        Write-Host "✅ Result: $($result.Match)"
    }
    
    Write-Host "`n📈 SUMMARY: $matches/$total matches, $errors errors" -ForegroundColor Green
    
    # Export results
    $Results | Export-Csv "migration-comparison.csv" -NoTypeInformation
    Write-Host "📄 Results exported to migration-comparison.csv" -ForegroundColor Blue

    if ($DryRun) {
        Write-Host "`n🟡 DRY RUN: No changes made, errors are informational only." -ForegroundColor Yellow
        exit 0
    }

    if (-not $DryRun -and $errors -gt 0) {
        exit 1
    }
}

Export-ModuleMember -Function @('Start-RepositoryAnalysis')