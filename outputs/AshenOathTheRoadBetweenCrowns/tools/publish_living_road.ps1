param(
    [Parameter(Mandatory = $true)][string]$Ticket,
    [Parameter(Mandatory = $true)][string]$Message,
    [Parameter(Mandatory = $true)][string[]]$CommitPaths,
    [string]$RuntimeEvidence = "",
    [switch]$AllowRegisteredWorktree,
    [ValidateSet('codex/masterpiece-rebuild', 'codex/art-recovery-anwen')]
    [string]$DevelopmentBranch = 'codex/masterpiece-rebuild',
    [string]$PythonPath = ""
)

$ErrorActionPreference = "Stop"
$OnWindows = [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT
$PathComparison = if ($OnWindows) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
$PublishBranch = if ($OnWindows) { $DevelopmentBranch } else { 'main' }
if (-not $PythonPath) {
    $PythonPath = if ($OnWindows) {
        'C:\Users\User\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe'
    } else { 'python3' }
}
$ProjectRoot = [IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$RepositoryRoot = [IO.Path]::GetFullPath((Split-Path -Parent (Split-Path -Parent $ProjectRoot)))
$CanonicalRoot = 'D:\Projects\AshenOath'
if (-not $OnWindows) {
    $worktrees = @(& git -C $RepositoryRoot worktree list --porcelain)
    if ($LASTEXITCODE -ne 0 -or -not $worktrees.Count -or -not $worktrees[0].StartsWith('worktree ')) {
        throw 'The primary Git worktree is unavailable.'
    }
    $CanonicalRoot = [IO.Path]::GetFullPath($worktrees[0].Substring(9))
}
if (-not $RepositoryRoot.Equals($CanonicalRoot, $PathComparison)) {
    if (-not $AllowRegisteredWorktree -or ($OnWindows -and [IO.Path]::GetPathRoot($RepositoryRoot) -ne 'D:\')) {
        throw "Publish from $CanonicalRoot, or explicitly allow a registered worktree of that repository."
    }
    $canonicalCommon = & git -C $CanonicalRoot rev-parse --path-format=absolute --git-common-dir
    if ($LASTEXITCODE -ne 0) { throw 'The canonical repository identity is unavailable.' }
    $actualCommon = & git -C $RepositoryRoot rev-parse --path-format=absolute --git-common-dir
    if ($LASTEXITCODE -ne 0 -or -not ([IO.Path]::GetFullPath($actualCommon)).Equals([IO.Path]::GetFullPath($canonicalCommon), $PathComparison)) {
        throw 'The release worktree does not share the canonical repository.'
    }
    $registered = @(& git -C $CanonicalRoot worktree list --porcelain | Where-Object {
        $_.StartsWith('worktree ') -and ([IO.Path]::GetFullPath($_.Substring(9))).Equals($RepositoryRoot, $PathComparison)
    })
    if ($LASTEXITCODE -ne 0 -or $registered.Count -ne 1) { throw 'The release directory is not a registered canonical worktree.' }
}
$RepositoryPrefix = $RepositoryRoot + [IO.Path]::DirectorySeparatorChar
if ($Ticket -notmatch '^(LR|MOBILE|BOOT|XP|OPT|WORLD-SAGA|FINISH|CAST)-\d{3}$') { throw 'Expected a supported project ticket ID.' }
if (-not $CommitPaths.Count) { throw 'Explicit authored and generated commit paths are required.' }
if ($RuntimeEvidence) {
    if ([IO.Path]::IsPathRooted($RuntimeEvidence)) { throw 'Runtime evidence must use a repository-relative path.' }
    $evidencePath = [IO.Path]::GetFullPath((Join-Path $RepositoryRoot $RuntimeEvidence))
    if (-not $evidencePath.StartsWith($RepositoryPrefix, $PathComparison) -or -not (Test-Path -LiteralPath $evidencePath -PathType Leaf)) {
        throw 'The specified targeted-runtime evidence is unavailable in this repository.'
    }
}
$WebRoot = Join-Path $RepositoryRoot 'web'
if ($OnWindows) {
    $LinkPath = Join-Path $RepositoryRoot '.vercel/project.json'
    if (-not (Test-Path -LiteralPath $LinkPath)) { throw 'Link this D: checkout to the existing ashenoath Vercel project first.' }
    $link = Get-Content -LiteralPath $LinkPath -Raw | ConvertFrom-Json
    if ($link.projectId -ne 'prj_hJ4rsZ7wOpK7XKVpbqGlMx3VjMSQ') { throw 'Refusing to deploy to a different Vercel project.' }
} else {
    $originPattern = '^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)RafaTahir/AshenOath(\.git)?/?$'
    $fetchUrls = @(& git -C $RepositoryRoot remote get-url --all origin)
    if ($LASTEXITCODE -ne 0 -or $fetchUrls.Count -ne 1 -or $fetchUrls[0] -notmatch $originPattern) {
        throw 'Expected origin to fetch from RafaTahir/AshenOath on GitHub.'
    }
    $pushUrls = @(& git -C $RepositoryRoot remote get-url --push --all origin)
    if ($LASTEXITCODE -ne 0 -or $pushUrls.Count -ne 1 -or $pushUrls[0] -notmatch $originPattern) {
        throw 'Expected origin to push to RafaTahir/AshenOath on GitHub.'
    }
}

$RunRoot = Join-Path $RepositoryRoot ('.release-gate/living-road/' + $Ticket + '-' + (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ'))
New-Item -ItemType Directory -Path $RunRoot | Out-Null
$NoHooks = Join-Path $RunRoot 'no-hooks'
New-Item -ItemType Directory -Path $NoHooks | Out-Null
$GitArguments = @('-C', $RepositoryRoot, '-c', "core.hooksPath=$NoHooks")
function Invoke-Git([string[]]$GitArgs) {
    & git @GitArguments @GitArgs
    if ($LASTEXITCODE -ne 0) { throw "Git failed: $($GitArgs[0]); retained checkpoint: $RunRoot" }
}

$branch = & git -C $RepositoryRoot branch --show-current
if ($LASTEXITCODE -ne 0 -or -not ([string]$branch).Equals($PublishBranch, $PathComparison)) { throw "Expected $PublishBranch." }
foreach ($relative in $CommitPaths) {
    if ($relative -match '[*?]' -or $relative.StartsWith(':') -or [IO.Path]::IsPathRooted($relative)) { throw "Use explicit repository-relative paths: $relative" }
    $absolute = [IO.Path]::GetFullPath((Join-Path $RepositoryRoot $relative))
    if (-not $absolute.StartsWith($RepositoryPrefix, $PathComparison)) { throw "Path escapes repository: $relative" }
}
Invoke-Git @('fetch', 'origin')
$remoteBranches = @('origin/main')
if ($OnWindows) { $remoteBranches += 'origin/' + $DevelopmentBranch }
foreach ($remoteBranch in $remoteBranches) {
    & git -C $RepositoryRoot merge-base --is-ancestor $remoteBranch HEAD
    if ($LASTEXITCODE -ne 0) { throw "$remoteBranch contains changes that must be integrated before publication." }
}

# Static byte/manifest inspection is part of packaging, not gameplay acceptance.
& $PythonPath (Join-Path $PSScriptRoot 'build_web_runtime_manifest.py') $WebRoot --check-existing
if ($LASTEXITCODE -ne 0) { throw 'Package identity or the shared deployment budget failed; nothing was committed or pushed.' }
$manifest = Get-Content -LiteralPath (Join-Path $WebRoot 'release_manifest.json') -Raw | ConvertFrom-Json
$receipt = [ordered]@{
    ticket = $Ticket
    phase = 'prepared'
    build_id = $manifest.build_id
    artifact_source = $manifest.source
    package_commit = ''
    user_acceptance = 'pending'
    runtime_testing = $(if ($RuntimeEvidence) { 'targeted_developer_checks_see_evidence' } else { 'not_run_user_owned' })
    runtime_evidence = $RuntimeEvidence
    production_url = 'https://ashenoath.vercel.app'
    deployment_method = 'git_automatic_production'
    development_branch = $(if ($OnWindows) { $DevelopmentBranch } else { $null })
    repository_root = $RepositoryRoot
}
function Save-Receipt {
    [IO.File]::WriteAllText((Join-Path $RunRoot 'publication.json'), (($receipt | ConvertTo-Json -Depth 8) + [Environment]::NewLine), [Text.UTF8Encoding]::new($false))
}
Save-Receipt

function Invoke-PublicationStep([string]$Action) {
    & $PythonPath (Join-Path $PSScriptRoot 'vercel_git_release.py') $Action --receipt (Join-Path $RunRoot 'publication.json')
    if ($LASTEXITCODE -ne 0) { throw "Publication stopped at $Action. Preserve and resume the receipt in $RunRoot; do not rebuild or recommit unchanged bytes." }
}

# Git owns remote builds and live assignment; publication does not change hosting
# settings or depend on an unrelated CLI API credential. Retain live rollback identity.
$previousResponse = Invoke-WebRequest -Uri 'https://ashenoath.vercel.app/release_manifest.json' -Headers @{'Cache-Control' = 'no-cache'} -TimeoutSec 60
$previousManifest = $previousResponse.Content | ConvertFrom-Json
if (-not $previousManifest.build_id -or -not $previousManifest.root_pck.sha256) { throw 'Current production identity is unavailable; nothing was committed or pushed.' }
$receipt.previous_production_manifest = $previousManifest
$receipt.hosting_configuration = 'unchanged_existing_git_integration'
Save-Receipt

# Explicit paths include authored source; --only leaves unrelated staged work alone.
Invoke-Git (@('add', '--') + $CommitPaths)
Invoke-Git (@('commit', '--only', '-m', $Message, '--') + $CommitPaths)
Invoke-PublicationStep 'bind'
if ($OnWindows) { Invoke-Git @('push', 'origin', ('HEAD:' + $DevelopmentBranch)) }

# Recheck main before the production push; never overwrite concurrent work.
Invoke-Git @('fetch', 'origin', 'main')
& git -C $RepositoryRoot merge-base --is-ancestor origin/main HEAD
if ($LASTEXITCODE -ne 0) { throw 'Main changed before the production push. Preserve this candidate and integrate before continuing.' }
Invoke-Git @('push', 'origin', 'HEAD:main')
$receipt = Get-Content -LiteralPath (Join-Path $RunRoot 'publication.json') -Raw | ConvertFrom-Json
$receipt.phase = 'git_push_complete_awaiting_vercel'
$receipt | Add-Member -NotePropertyName deployment_status -NotePropertyValue 'provider_managed_not_verified' -Force
Save-Receipt
Write-Host "Pushed $Ticket : $($receipt.package_commit); Vercel builds and publishes automatically."
Write-Host "Receipt: $RunRoot/publication.json"
Write-Host 'No CLI upload, remote-build polling, HTTP campaign or manual promotion was performed.'
Write-Host 'User acceptance remains pending. Targeted developer checks, when authorized, are described only in the referenced evidence.'
