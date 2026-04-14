# Azure DevOps to GitHub Migration Tool

## Overview

This repository provides a toolkit to **automate the migration of repositories and pipelines from Azure DevOps to GitHub**.  
It supports both manual and automated (agentic AI) workflows, and is designed for engineers to use with minimal prior knowledge.
It supports both **sequential** and **parallel** migration, robust error handling, and detailed summary reporting.

---

## How does it work?

- Reads your migration settings and list of repositories from YAML config files.
- Uses PowerShell scripts and modules to perform the migration.
- Can be run via **GitHub Actions** (CI/CD in the cloud) or **locally** (on your machine).
- Supports **agentic AI** (like GitHub Copilot Chat) for interactive, guided migration and scheduling.

---

## Features

- **Migrate repositories** from Azure DevOps to GitHub
- **Skip** repositories that already exist on GitHub
- **Migrate Azure DevOps Pipelines** using the GitHub Pipeline Migrator tool
- **Create a PR** in the target repo with auto-generated GitHub Actions for review
- **Parallel or sequential migration** (configurable)
- **Robust existence checks** for projects and repos before migration
- **Detailed summary** of migration results

---

## Requirements

- **PowerShell 7+**
- **Two Personal Access Tokens (PATs):**
  - Azure DevOps PAT
  - GitHub PAT

---

## Configuration

### 1. Edit `config/config.yml`

```yaml
migration:
  source:
    azure_devops:
      organization: "YourdevopsOrgname"
      instance_url: "https://dev.azure.com"
      project: "YourProjectname"
  target:
    github:
      organization: "YourGitHubOrgname"
      instance_url: "https://github.com"

settings:
  parallelism: false   # true for parallel, false for sequential
  dry_run: false         # true for dry run and checking all the ticks before starting the migration
  timed_dry_run: false   #True for timed dry run to measure an estimated time for how long the rest of the migration will look like
  validate_first: true
  create_pull_requests: true
  output_directory: "tmp/output"
```

### 2. Edit `config/repositories.yml`

```yaml
repositories:
  - ado:
      project: "YourProjectName"
      repo: "my-awesome-app"
    github:
      repo: "my-awesome-app"
    pipeline_id: 42                # Optional: pipeline number for migration
```
### 3. Edit `.github/workflows/repo-migration.yml`

```yaml
     - name: Migrate Repositories
       shell: pwsh
       env:
         AZURE_DEVOPS_ACCESS_TOKEN: ${{ secrets.AZURE_DEVOPS_ACCESS_TOKEN }}
         GH_TOKEN: ${{ secrets.GH_TOKEN }}
       continue-on-error: true
       run: |
        ./scripts/migrate-repos.ps1 -RepositoriesFile /path to yml file for which you need to migrate the repositories
```
---

## How It Works

1. **Reads configuration** from YAML files.
2. **Validates** Azure DevOps and GitHub credentials.
3. **Checks** if each Azure DevOps project and repo exists before migration.
4. **Runs migration** for each repo (sequentially or in parallel).
5. **Handles errors** and skips already-migrated repos.
6. **Prints a summary** table of all migration results.

---

## Running the Migration

### Option 1: **GitHub Actions**

1. **Fork this repo** to your GitHub account.
2. **Add your tokens as repository secrets:**
   - `AZURE_DEVOPS_ACCESS_TOKEN`
   - `GH_TOKEN`
3. **Go to the Actions tab** in your forked repo.
4. **Run the workflow:**  
   - Select **ADO Repo Migration Demo** to migrate repositories.
   - Select **Pipeline Migration** to migrate build pipelines.
5. **(Optional) Schedule migrations:**  
   - Edit the `on.schedule` block in `.github/workflows/repo-migration.yml` for scheduled runs (main branch only) and the vlovk to specify the path of repo.yml file for the action to know what set of repositories to migrate.

### Option 2: **Run Locally**

Set your environment variables:

```sh
export AZURE_DEVOPS_ACCESS_TOKEN="paste_your_ado_token_here"
export GH_TOKEN="paste_your_github_token_here"
```

Run the migration:

```pwsh
# Validate configuration and credentials
./run.ps1 validate

# Migrate repositories (respects parallelism setting)
./run.ps1 repos

# Test pipeline migration (dry run)
./run.ps1 pipelines -DryRun

# Actually migrate pipelines
./run.ps1 pipelines

# Analyze migration results
./run.ps1 analyze
```
### **Option 3: Agentic AI (e.g., GitHub Copilot Chat)**

- Open Copilot Chat in VS Code.
- Type `/prompt migration` to activate the migration agent.
- The agent will guide you through:
  - Selecting migration type (dry run, parallel, sequential)
  - Scheduling migrations (updates workflow files and pushes changes)
  - Checking migration status
- The agent follows instructions in `.github/prompts/migration.prompt.md`.

### **Option 4: Agentic AI: Advanced Scheduling**

If you want to set scheduled migration for different set of repositories at different set of timethen:
You can prompt Agentic Panel "Can you create two new ADO Repo Migration Demo workflow file with scheduled migration one starting the migration at "X" PM aest at "y" date with referencing the repositories from config/repositoriesx.yml file and other migration starting at "X" PM AEST at "Y" date with referencing the repositories from config/repositoriesy.yml file

---

## How to Get PAT Tokens

**Azure DevOps Token:**
- Go to Azure DevOps → Click your profile → Personal Access Tokens
- Create a new token with: Code (read), Build (read), Project (read)
- Copy and save the token

**GitHub Token:**
- Go to GitHub → Settings → Developer settings → Personal access tokens
- Create a new token with: repo, workflow
- Copy and save the token

---

## Project Structure

```
ado-to-gh-migrator/
│
├── .gitattributes
├── .gitignore
├── MigrationOrchestrator.ps1      # (Orchestration/root script)
├── README.md
├── run.ps1                        # Helper script for local runs
├── validate.ps1                   # Script to validate configuration
│
├── .github/
│   └── workflows/
│       ├── adopipeline-migration.yml   # GitHub Actions workflow for pipeline migration
│       └── repo-migration.yml         # GitHub Actions workflow for repo migration
│
├── config/
│   ├── config.yml                 # Global migration settings (PATs, orgs, flags)
│   └── repositories.yml           # List of repositories to migrate
│
├── data/                          # (Reserved for data files, if any)
│
├── modules/
│   ├── AnalysisEngine.psm1        # Analysis/reporting logic
│   ├── ConfigManager.psm1         # Loads and validates config files
│   ├── MigrationEngine.psm1       # Repo migration logic and orchestration
│   └── PipelineEngine.psm1        # Pipeline migration logic
│
├── reports/
│   └── templates/                 # Report templates (if used)
│
└── scripts/
    ├── analyze.ps1                # Script to analyze migration results
    ├── migrate-pipelines.ps1      # Entry point for pipeline migration
    └── migrate-repos.ps1          # Entry point for repo migration
```

- **config/**: YAML configuration files.
- **modules/**: PowerShell modules for config, migration, analysis, and pipelines.
- **scripts/**: Entry point scripts for migration and analysis.
- **reports/**: Templates for reporting (if used).
- **.github/workflows/**: GitHub Actions CI/CD workflows.
- **run.ps1, validate.ps1, MigrationOrchestrator.ps1**: Helper and orchestration scripts.
- **data/**: Reserved for data files (if any).

---

## Notes

- **Parallel migration** is recommended for large batches; sequential is easier for debugging.
- **Dry run mode** lets you test the migration process without making changes.
- The tool provides clear error messages and a summary for each migration.

---

## Support

For issues or questions, please open an issue on GitHub