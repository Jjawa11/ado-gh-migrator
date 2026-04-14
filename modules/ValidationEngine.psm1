function Test-AzureDevOpsPAT {
    param(
        [string]$PAT,
        [string]$Org
    )
    $uri = "https://dev.azure.com/$Org/_apis/projects?api-version=6.0"
    $headers = @{
        Authorization = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$PAT"))
    }
    try {
        $response = Invoke-WebRequest -Uri $uri -Headers $headers -Method Get -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            Write-Host "✅ Azure DevOps PAT is valid." -ForegroundColor Green
            return $true
        } else {
            Write-Host "❌ Azure DevOps PAT is INVALID or does not have required permissions!" -ForegroundColor Red
            Write-Host "🔎 Status code: $($response.StatusCode)" -ForegroundColor DarkRed
            return $false
        }
    } catch {
        Write-Host "❌ Azure DevOps PAT is INVALID or does not have required permissions!" -ForegroundColor Red
        Write-Host "🔎 Error: $($_.Exception.Message)" -ForegroundColor DarkRed
        return $false
    }
}

function Test-AzureDevOpsProject {
    param(
        [string]$PAT,
        [string]$Org,
        [string]$Project
    )
    $uri = "https://dev.azure.com/$Org/_apis/projects?api-version=6.0"
    $headers = @{
        Authorization = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$PAT"))
    }
    try {
        # Write-Host "🔄 Sending request to check if Azure DevOps project '$Project' exists..." -ForegroundColor Cyan
        $response = Invoke-RestMethod -Uri $uri -Headers $headers -Method Get -ErrorAction Stop
        foreach ($proj in $response.value) {
            if ($proj.name -eq $Project) {
                # Write-Host "✅ Project '$Project' found in Azure DevOps organization '$Org'." -ForegroundColor Green
                return $true
            }
        }
        # Write-Host "❌ Project '$Project' not found in Azure DevOps organization '$Org'." -ForegroundColor Yellow
        return $false
    } catch {
        # Write-Host "❌ Failed to check project '$Project' in Azure DevOps organization '$Org'." -ForegroundColor Red
        Write-Host "🔎 Error: $($_.Exception.Message)" -ForegroundColor DarkRed
        return $false
    }
}

function Test-AzureDevOpsRepo {
    param(
        [string]$PAT,
        [string]$Org,
        [string]$Project,
        [string]$Repo
    )
    $uri = "https://dev.azure.com/$Org/$Project/_apis/git/repositories?api-version=6.0"
    $headers = @{
        Authorization = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$PAT"))
    }
    try {
        # Write-Host "🔄 Sending request to check if repository '$Repo' exists in project '$Project'..." -ForegroundColor Cyan
        $response = Invoke-RestMethod -Uri $uri -Headers $headers -Method Get -ErrorAction Stop
        foreach ($r in $response.value) {
            if ($r.name -eq $Repo) {
                # Write-Host "✅ Repository '$Repo' found in project '$Project'." -ForegroundColor Green
                return $true
            }
        }
        # Write-Host "❌ Repository '$Repo' not found in project '$Project'." -ForegroundColor Yellow
        return $false
    } catch {
        # Write-Host "❌ Failed to check repository '$Repo' in project '$Project'." -ForegroundColor Red
        Write-Host "🔎 Error: $($_.Exception.Message)" -ForegroundColor DarkRed
        return $false
    }
}

function Test-GitHubRepoExists {
    param(
        [string]$PAT,
        [string]$Org,
        [string]$Repo
    )
    $headers = @{
        Authorization = "token $PAT"
        Accept = "application/vnd.github.v3+json"
        UserAgent = "PowerShell"
    }
    $uri = "https://api.github.com/repos/$Org/$Repo"
    try {
        $response = Invoke-RestMethod -Uri $uri -Headers $headers -Method Get -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

Export-ModuleMember -Function @(
    'Test-AzureDevOpsPAT',
    'Test-AzureDevOpsProject',
    'Test-AzureDevOpsRepo',
    'Test-GitHubRepoExists'
)