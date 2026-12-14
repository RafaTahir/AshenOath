param(
    [string]$OutputDirectory = "",
    [string]$BuildId = "",
    [string]$GodotPath = "D:/Tools/Godot/4.6.3/Godot_v4.6.3-stable_win64_console.exe",
    [string]$PythonPath = "D:/Tools/Python/3.12.10-embedded/python.exe",
    [switch]$SkipWebCopy,
    [switch]$BuildVoices,
    [switch]$FinalizeExistingVoices,
    [switch]$DialogueVoicesOnly,
    [switch]$CharacterAssetsOnly,
    [switch]$ReuseCommittedAssets,
    [switch]$Publish,
    [string]$PublishMessage = "",
    [string]$Ticket = "",
    [ValidateSet('codex/masterpiece-rebuild', 'codex/art-recovery-anwen')]
    [string]$DevelopmentBranch = 'codex/masterpiece-rebuild',
    [string[]]$PublishPaths = @()
)

# Production packaging by default. Use -Publish to delegate the selected
# source and generated artifacts to the Git publisher. Vercel deploys through
# its Git integration after the push.
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "release_process.ps1")
$IsWindowsHost = [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT
$ProjectRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$RepositoryRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent (Split-Path -Parent $ProjectRoot)))
$GeneratedRoot = Join-Path $RepositoryRoot ".release-gate"
$WebRoot = Join-Path $RepositoryRoot "web"
$ArtGatePath = Join-Path $RepositoryRoot 'art_source/art_recovery_v2/quality_gate.json'
if ($ReuseCommittedAssets -and -not (Test-Path -LiteralPath $ArtGatePath -PathType Leaf)) { throw 'Committed-asset reuse requires the existing art publication gate.' }
if (Test-Path -LiteralPath $ArtGatePath) {
    $ArtGate = Get-Content -LiteralPath $ArtGatePath -Raw | ConvertFrom-Json
    $CandidateAuthorization = $ArtGate.status -eq 'user_authorized_candidate_publication' -and $ArtGate.publication_authorized -eq $true
    if ($ArtGate.status -ne 'user_accepted_for_publication' -and -not $CandidateAuthorization) {
        throw "Art-quality production hold: $($ArtGate.reason) Review slices locally; do not package/publish rejected assets. Gate: $ArtGatePath"
    }
    if (-not $CandidateAuthorization) { foreach ($AssetId in $ArtGate.required_asset_ids) {
        $Review = $ArtGate.$AssetId
        if (-not $Review -or -not $Review.user_accepted) { throw "Missing user art acceptance: $AssetId" }
        foreach ($Category in $ArtGate.required_categories) {
            if ([int]$Review.scores.$Category -lt [int]$ArtGate.minimum_visual_score) {
                throw "Art gate failed: $AssetId / $Category"
            }
        }
        foreach ($View in $ArtGate.required_evidence) {
            $Evidence = $Review.evidence_paths.$View
            if (-not $Evidence -or -not (Test-Path -LiteralPath $Evidence -PathType Leaf)) {
                throw "Missing art evidence: $AssetId / $View"
            }
        }
    } }
}
$DeploymentPolicy = Get-Content -LiteralPath (Join-Path $ProjectRoot 'data/deployment_policy.json') -Raw | ConvertFrom-Json
if ($ReuseCommittedAssets -and ($CharacterAssetsOnly -or $BuildVoices)) { throw '-ReuseCommittedAssets cannot rebuild characters or voices.' }
if ($Publish -and $SkipWebCopy) { throw "-Publish requires the generated web transport to be copied." }
if ($Publish -and (-not $PublishPaths.Count -or $Ticket -notmatch '^(LR|OPT)-\d{3}$')) { throw "-Publish requires a supported ticket ID and explicit -PublishPaths for authored source." }

function Assert-Within([string]$Path, [string]$Root) {
    $resolved = [System.IO.Path]::GetFullPath($Path)
    $boundary = [System.IO.Path]::GetFullPath($Root).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $comparison = if ($IsWindowsHost) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    if (-not $resolved.StartsWith($boundary, $comparison)) {
        throw "Build output must stay within $boundary : $resolved"
    }
    return $resolved
}

function Invoke-BuildProcess([string]$Executable, [string[]]$Arguments, [string]$LogName) {
    if ($Executable -eq $GodotPath) { $Arguments = @('--log-file', (Join-Path $LogRoot ($LogName + '.engine.log'))) + $Arguments }
    $Arguments = Get-AshenCompilerArguments $Executable $Arguments
    $quoted = @($Arguments | ForEach-Object { '"' + $_.Replace('"', '\"') + '"' })
    $stdout = Join-Path $LogRoot ($LogName + ".stdout.log")
    $stderr = Join-Path $LogRoot ($LogName + ".stderr.log")
    Write-Host ("Building: {0}" -f $LogName)
    $processOptions = @{
        FilePath = $Executable
        ArgumentList = $quoted -join ' '
        WorkingDirectory = $ProjectRoot
        Wait = $true
        PassThru = $true
        RedirectStandardOutput = $stdout
        RedirectStandardError = $stderr
    }
    $process = Start-AshenCompilerProcess $processOptions $OutputDirectory
    if ($Executable -eq $GodotPath) {
        # Godot may return zero after reporting an unsuccessful script import.
        # These are compiler diagnostics from this build process, not a QA run.
        $compilerDiagnostics = @(Select-String -LiteralPath @($stdout, $stderr) -Pattern '(?i)^ERROR:|SCRIPT ERROR:|Failed to load script|Error parsing script')
        if ($compilerDiagnostics.Count -gt 0) {
            foreach ($diagnostic in $compilerDiagnostics) { Write-Host $diagnostic.Line -ForegroundColor Red }
            throw "$LogName compilation failed. Build logs: $stdout ; $stderr"
        }
    }
    if ($process.ExitCode -ne 0) {
        throw "$LogName build failed with exit $($process.ExitCode). Build logs: $stdout ; $stderr"
    }
}

if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw "Pinned Godot executable is unavailable: $GodotPath" }
if (-not (Test-Path -LiteralPath $PythonPath -PathType Leaf)) { throw "Pinned Python executable is unavailable: $PythonPath" }
$SourceCommit = (& git -C $RepositoryRoot rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or -not $SourceCommit) { throw "A source revision is needed for release packaging." }
if (-not $BuildId) { $BuildId = "story-$((Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ'))-$($SourceCommit.Substring(0,12))" }

if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $GeneratedRoot "story-release"
} elseif (-not [System.IO.Path]::IsPathRooted($OutputDirectory)) {
    $OutputDirectory = Join-Path $RepositoryRoot $OutputDirectory
}
$OutputDirectory = Assert-Within $OutputDirectory $GeneratedRoot
$ExportRoot = Join-Path $OutputDirectory "export"
$PackRoot = Join-Path $OutputDirectory "runtime-packs"
$LogRoot = Join-Path $OutputDirectory "logs"
if (Test-Path -LiteralPath (Join-Path $ExportRoot "index.pck")) {
    throw "A prior packaged candidate exists here. Use a fresh -OutputDirectory under .release-gate; the prior candidate is preserved."
}
foreach ($directory in @($ExportRoot, $PackRoot, $LogRoot)) {
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
}

if ($ReuseCommittedAssets) {
    # Reuse only immutable, committed production derivatives. Script-bearing
    # packs are still exported below; this never copies old executable packs.
    $assetBaseline = (& git -C $RepositoryRoot rev-parse --verify origin/main).Trim()
    if ($LASTEXITCODE -ne 0) { throw 'Committed-asset reuse requires the fetched production branch.' }
    & git -C $RepositoryRoot merge-base --is-ancestor $assetBaseline HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Integrate production before reusing its asset derivatives.' }
    $relativeProject = $ProjectRoot.Substring($RepositoryRoot.Length).TrimStart('\','/').Replace('\','/')
    $reusePaths = @('art_source/art_recovery_v2', 'plans/living-road/music-samples') + @(
        'assets','assets_external','data','scenes','shaders',
        'scripts/asset_spawn_helper.gd','scripts/character_animation_driver.gd',
        'scripts/character_identity_profile.gd','scripts/character_role_spec.gd',
        'tools/build_prepared_actors.gd','tools/build_prepared_audio.gd',
        'tools/split_prepared_audio.gd','tools/build_living_cast_libraries.gd',
        'tools/build_living_cast_stage2_libraries.gd','tools/build_prepared_companion.gd',
        'tools/build_living_cast_station_props.gd','tools/build_living_world_blender.gd',
        'tools/build_story_score.py'
    ) | ForEach-Object { if ($_.StartsWith('art_source/') -or $_.StartsWith('plans/')) { $_ } else { "$relativeProject/$_" } }
    $changedInputs = @(& git -C $RepositoryRoot diff --name-only $assetBaseline HEAD -- @reusePaths)
    if ($LASTEXITCODE -ne 0 -or $changedInputs.Count) { throw "Asset inputs changed; use the full production build. Changed paths: $($changedInputs -join ', ')" }
    $dirtyInputs = @(& git -C $RepositoryRoot status --porcelain -- @reusePaths)
    if ($LASTEXITCODE -ne 0 -or $dirtyInputs.Count) { throw 'Asset inputs have local changes; do not reuse uncommitted derivatives.' }
    $reuseReceipt = [ordered]@{
        policy = 'unchanged_committed_derivatives_v1'
        baseline_commit = $assetBaseline
        source_commit = $SourceCommit
        compared_paths = $reusePaths
        committed_and_worktree_inputs_unchanged = $true
        script_bearing_packs_reexported = $true
        actor_package_integrity = 'required_after_export'
        visual_acceptance = 'not_established_by_reuse'
    }
    [IO.File]::WriteAllText((Join-Path $OutputDirectory 'asset-reuse.json'), (($reuseReceipt | ConvertTo-Json -Depth 5) + [Environment]::NewLine), [Text.UTF8Encoding]::new($false))
}

# Keep Windows awake only while the build is active. Closing the laptop lid
# or manually suspending the system remains under the user's control.
if ($IsWindowsHost) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class AshenOathBuildPower {
    [DllImport("kernel32.dll")]
    public static extern uint SetThreadExecutionState(uint flags);
}
'@
    [AshenOathBuildPower]::SetThreadExecutionState([uint32]2147483649) | Out-Null
}
try {
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "verify_native_attack_profiles.py"), "--project", $ProjectRoot) "native-attack-profiles"
if (-not $CharacterAssetsOnly) {
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "build_source_catalog.py")) "source-catalog"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "prepare_runtime_dialogue.py")) "runtime-dialogue"
}
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "prepare_runtime_pack_layout.py"), "--defer-environment") "pack-layout"
$DesignPackCast = Test-Path (Join-Path $ProjectRoot "data/design_pack_assets.json")
if (-not $CharacterAssetsOnly -and -not $ReuseCommittedAssets) {
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "build_story_score.py")) "story-score"
if (-not $DesignPackCast) {
    Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "build_living_faces.py")) "living-faces"
}
if ($BuildVoices) {
    $VoiceArguments = @((Join-Path $PSScriptRoot "build_story_voices.py"), "--all-scenes")
    if ($FinalizeExistingVoices) { $VoiceArguments += "--finalize-existing" }
    if ($DialogueVoicesOnly) { $VoiceArguments += "--dialogue-only" }
    Invoke-BuildProcess $PythonPath $VoiceArguments "story-voices"
}
}
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--editor", "--import", "--quit") "import"
if (-not $CharacterAssetsOnly) {
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "verify_greyfen_social.gd"), "--", "--collision-only", "--pack-layout") "prepared-social-collision"
}
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "compile_runtime_services.gd")) "runtime-services-compile"
# EnemyAI is demand-loaded after the menu, so editor import alone can miss a
# parser failure that disables every encounter. Compile it without running it.
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--check-only", "--script", "res://scripts/enemy_ai.gd") "enemy-runtime-compile"
foreach ($script in @("greyfen_life_controller", "story_state", "hud")) {
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--check-only", "--script", "res://scripts/$script.gd") ("compile-" + $script)
}
if (-not $CharacterAssetsOnly) {
if (-not $ReuseCommittedAssets) {
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "split_prepared_audio.gd")) "prepared-audio-split"
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_audio.gd"), "--", "--approved-arrangements") "approved-arrangements"
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_living_cast_station_props.gd")) "living-cast-station-props"
}
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_zone_geometry.gd")) "prepared-zone-geometry"
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_directional_gaits.gd")) "directional-gaits"
if (-not $DesignPackCast) {
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_bracken_asset.gd")) "bracken-asset"
}
}
if ($CharacterAssetsOnly) {
    # Tree delivery is now source-aligned too. The focused character build can
    # prepare these three shared meshes without rebaking unrelated zone geometry.
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_zone_geometry.gd"), "--", "--forest-trees-only") "prepared-forest-geometry"
}
$HasLivingCampaign = Test-Path -LiteralPath (Join-Path $ProjectRoot "scripts/campaign_revision.gd") -PathType Leaf
if (-not $HasLivingCampaign) {
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_living_cast_libraries.gd")) "living-cast-libraries"
}
if ($HasLivingCampaign) {
    # Stages 2-4 deliver separately compiled libraries. Their presence alone
    # does not establish that they match the current authored Blender sources.
    $CastDeliveryVerifier = Join-Path $PSScriptRoot "verify_living_cast_delivery.py"
    if (-not (Test-Path -LiteralPath $CastDeliveryVerifier -PathType Leaf)) {
        throw "Combined living-cast source requires its delivery verifier; integrate the complete asset handoff before packaging."
    }
    $CommunityPackVerifier = Join-Path $PSScriptRoot "community_acceptance_packs.py"
    if (-not (Test-Path -LiteralPath $CommunityPackVerifier -PathType Leaf)) {
        throw "Combined living-cast source requires the final Web archive verifier; integrate the complete asset handoff before packaging."
    }
    # Moving scenery and its rebuilt static surroundings are one delivery.
    # Validate their union before collecting dependencies or hashing packs.
    foreach ($SceneryStep in @('build_living_world_blender.gd', 'verify_living_world_split.gd')) {
        $SceneryScript = Join-Path $PSScriptRoot $SceneryStep
        if (-not (Test-Path -LiteralPath $SceneryScript -PathType Leaf)) {
            throw "Combined living-cast source requires $SceneryStep; integrate the complete scenery handoff before packaging."
        }
    }
    if (-not $ReuseCommittedAssets) {
        Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_living_world_blender.gd")) "living-world-compile"
        Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "verify_living_world_split.gd")) "living-world-union"
    }
}
if ($HasLivingCampaign) {
    # Measured grips are bound to exact prepared scenes. Repacking identical
    # source geometry can change Godot's serialized bytes and break the proof.
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_actors.gd"), "--", "--verify-existing-scenes") "verified-prepared-actors"
} else {
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_actors.gd")) "prepared-actors"
}
if ($HasLivingCampaign -and -not $ReuseCommittedAssets) {
    # Strict grip metadata binds the final prepared geometry. Refresh only
    # library ownership afterward so the verified actor bytes stay unchanged.
    $FaceRepairHelper = Join-Path $RepositoryRoot 'art_source/art_recovery_v2/tools/face_repair_provenance.py'
    if (Test-Path -LiteralPath $FaceRepairHelper -PathType Leaf) {
        Invoke-BuildProcess $PythonPath @($FaceRepairHelper, '--repository', $RepositoryRoot, '--write-admission', 'art_source/art_recovery_v2/evidence/lower_face_repair_20261111/admission.json') 'face-repair-provenance'
    }
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_living_cast_libraries.gd"), "--", "--require-activity-grips") "living-cast-libraries"
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_living_cast_stage2_libraries.gd"), "--", "--require-activity-grips") "living-cast-stage2-libraries"
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_actors.gd"), "--", "--refresh-library-ownership") "prepared-actor-library-ownership"
    Invoke-BuildProcess $PythonPath @($CastDeliveryVerifier, "--repository", $RepositoryRoot, "--verify-stage2-props", "--output", (Join-Path $LogRoot "living-cast-delivery.json")) "living-cast-delivery"
    # The companion preserves its raw-root contract, not enemy-role normalization.
    foreach ($CompanionStep in @('build_prepared_companion.gd', 'verify_prepared_companion.gd')) {
        if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot $CompanionStep) -PathType Leaf)) {
            throw "Combined living-cast source requires $CompanionStep; integrate the complete companion handoff before packaging."
        }
    }
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_prepared_companion.gd")) "prepared-companion"
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "verify_prepared_companion.gd"), "--", "--visual-only") "prepared-companion-integrity"
}
# Apply the freshly verified tree derivatives before collecting environment
# dependencies. Otherwise the previous raw OBJ selections resurrect their MTL
# textures for another build, despite no runtime tree using those materials.
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "prepare_runtime_pack_layout.py"), "--defer-environment", "--require-prepared-forest") "prepared-geometry-pack-layout"
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--script", (Join-Path $PSScriptRoot "build_environment_dependencies.gd")) "environment-material-dependencies"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "prepare_runtime_pack_layout.py")) "prepared-actor-pack-layout"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "runtime_pack_validation.py"), (Join-Path $ProjectRoot "runtime_pack_manifest.json")) "runtime-pack-graph"

# Opening and campaign packs carry zone scripts and base carries scripts/data.
# They must never be reused from an earlier release: load_resource_pack can
# otherwise override freshly exported core code. This build intentionally
# exports all asset packs too, avoiding unproven cross-build cache assumptions.
$PackLayout = Get-Content -LiteralPath (Join-Path $ProjectRoot 'runtime_pack_manifest.json') -Raw | ConvertFrom-Json
$packs = @($PackLayout.pack_presets.psobject.Properties | ForEach-Object { @{ id = $_.Name; preset = [string]$_.Value } })
$records = @()
foreach ($pack in $packs) {
    $artifactName = $pack.id + ".pck"
    $target = Join-Path $PackRoot $artifactName
    Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--export-pack", $pack.preset, $target) ("pack-" + $pack.id)
    $info = Get-Item -LiteralPath $target
    $records += [ordered]@{
        id = $pack.id
        version = $BuildId
        preset = $pack.preset
        artifact = $artifactName
        bytes = [int64]$info.Length
        sha256 = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
        status = "candidate_external"
        log = "logs/pack-$($pack.id).stdout.log"
    }
}
$MetadataReceipt = Join-Path $OutputDirectory "pack-metadata-compaction.json"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "compact_runtime_packs.py"), "--root-pack", (Join-Path $PackRoot "base.pck"), "--pack-dir", $PackRoot, "--report", $MetadataReceipt) "pack-metadata-compaction"
# Compaction preserves resource payloads but changes container identities.
# Bind the exact final bytes before the manifest is embedded in the Web root.
foreach ($record in $records) {
    $target = Join-Path $PackRoot $record["artifact"]
    $record["bytes"] = [int64](Get-Item -LiteralPath $target).Length
    $record["sha256"] = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
}
$candidatePath = Join-Path $PackRoot "runtime_pack_candidates.json"
$candidate = [ordered]@{
    schema_version = 2
    generated_at_utc = (Get-Date).ToUniversalTime().ToString("o")
    build_id = $BuildId
    generated_from_commit = $SourceCommit
    # Builds can include uncommitted generated manifests or implementation work.
    # Do not imply a clean/verified source snapshot from HEAD alone.
    source_dirty = $true
    artifact_directory = $PackRoot
    artifacts_are_external = $true
    max_deployment_bytes = [int64]$DeploymentPolicy.max_deployment_bytes
    deployment_policy_id = [string]$DeploymentPolicy.id
    total_bytes = [int64](($records | ForEach-Object { $_.bytes } | Measure-Object -Sum).Sum)
    packs = $records
    errors = @()
}
$candidateJson = ($candidate | ConvertTo-Json -Depth 8) + [System.Environment]::NewLine
[System.IO.File]::WriteAllText($candidatePath, $candidateJson, [System.Text.UTF8Encoding]::new($false))

# Embed the current external-pack identities before exporting index.pck.
$runtimeManifest = Join-Path $ProjectRoot "runtime_pack_manifest.json"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "sync_runtime_pack_manifest.py"), $runtimeManifest, $candidatePath, "--build-id", $BuildId, "--source-commit", $SourceCommit) "pack-manifest"
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ProjectRoot, "--export-release", "Web Browser", (Join-Path $ExportRoot "index.html")) "web-production"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "compact_runtime_packs.py"), "--root-pack", (Join-Path $ExportRoot "index.pck"), "--verify-authority", $MetadataReceipt) "pack-metadata-authority"
$ResourceCheckRoot = Assert-Within (Join-Path $OutputDirectory "isolated-resource-check") $OutputDirectory
New-Item -ItemType Directory -Force -Path $ResourceCheckRoot | Out-Null
if (@(Get-ChildItem -LiteralPath $ResourceCheckRoot -Force).Count -gt 0) {
    throw "Packed resource check requires an empty isolated directory: $ResourceCheckRoot"
}
# The Web root exports the full script dependency graph, unlike standalone base.
# Mount only exported files so authored resources cannot hide missing content.
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ResourceCheckRoot, "--main-pack", (Join-Path $ExportRoot "index.pck"), "--script", (Join-Path $PSScriptRoot "verify_web_root_startup.gd")) "web-root-startup-script"
# This instantiates resources without running a world, before gzip transport.
Invoke-BuildProcess $GodotPath @("--headless", "--path", $ResourceCheckRoot, "--main-pack", (Join-Path $ExportRoot "index.pck"), "--script", (Join-Path $PSScriptRoot "verify_prepared_actor_package.gd"), "--", "--pack-dir", $PackRoot) "prepared-actor-package"
Copy-Item -LiteralPath $runtimeManifest -Destination (Join-Path $ExportRoot "runtime_pack_manifest.json") -Force
# Existing hosting serves index.wasm with Content-Encoding: gzip. The builder
# preserves that format, injects the shell build/cache identity and writes hashes.
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "build_web_runtime_manifest.py"), $ExportRoot, "--runtime-pack-manifest", $runtimeManifest, "--pack-dir", $PackRoot, "--source-commit", $SourceCommit, "--compress-wasm", "--index-voices") "web-manifest"
Invoke-BuildProcess $PythonPath @((Join-Path $PSScriptRoot "verify_web_export.py"), $ExportRoot, "--compile-with-godot", $GodotPath, "--json-report", (Join-Path $OutputDirectory "package-integrity.json")) "packed-script-compile"
if ($HasLivingCampaign) {
    Invoke-BuildProcess $PythonPath @($CommunityPackVerifier, "--export", $ExportRoot) "community-web-residency"
}

$releaseManifest = Get-Content -LiteralPath (Join-Path $ExportRoot "release_manifest.json") -Raw | ConvertFrom-Json
if ($ArtGate -and $ArtGate.full_release_max_bytes) {
    $RecoveryBytes = [int64]((Get-ChildItem -LiteralPath $ExportRoot -File -Recurse | Measure-Object -Property Length -Sum).Sum)
    if ($RecoveryBytes -ge [int64]$ArtGate.full_release_max_bytes) {
        throw "Art-recovery package is $RecoveryBytes bytes; it must be strictly below $($ArtGate.full_release_max_bytes) bytes. Preserve content and report the deficit; do not publish."
    }
}
$candidate.selected_web_export = [ordered]@{
    build_id = $BuildId
    artifact_directory = $ExportRoot
    generated_from_commit = $SourceCommit
    artifacts_total_bytes = $releaseManifest.artifacts_total_bytes
    root_pck_sha256 = $releaseManifest.root_pck.sha256
    note = "Selected export uses gzip transport; native pack records describe decoded build artifacts."
}
[IO.File]::WriteAllText((Join-Path $ProjectRoot "runtime_pack_candidates.json"), (($candidate | ConvertTo-Json -Depth 10) + [Environment]::NewLine), [Text.UTF8Encoding]::new($false))

if (-not $SkipWebCopy) {
    New-Item -ItemType Directory -Force -Path $WebRoot | Out-Null
    $oldManifestPath = Join-Path $WebRoot "release_manifest.json"
    $previousFiles = @()
    if (Test-Path -LiteralPath $oldManifestPath) {
        $oldManifest = Get-Content -LiteralPath $oldManifestPath -Raw | ConvertFrom-Json
        $previousFiles = @($oldManifest.artifacts | ForEach-Object { [string]$_.path }) + @("release_manifest.json")
    }
    $backupRoot = Join-Path $OutputDirectory "previous-web"
    foreach ($relative in $previousFiles) {
        # Only known generated transport files are eligible for cleanup. Hosting
        # configuration and any other user-owned web files are retained.
        if ($relative -notmatch '^(index\.[^/\\]+|runtime_pack_manifest\.json|release_manifest\.json|packs/[^/\\]+\.pck|engine/[a-f0-9]{24}/index\.[^/\\]+)$') { continue }
        $oldFile = Assert-Within (Join-Path $WebRoot $relative) $WebRoot
        if (-not (Test-Path -LiteralPath $oldFile -PathType Leaf)) { continue }
        $backup = Assert-Within (Join-Path $backupRoot $relative) $backupRoot
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $backup) | Out-Null
        Copy-Item -LiteralPath $oldFile -Destination $backup -Force
        if (-not (Test-Path -LiteralPath (Join-Path $ExportRoot $relative) -PathType Leaf)) {
            Remove-Item -LiteralPath $oldFile -Force
        }
    }
    foreach ($file in Get-ChildItem -LiteralPath $ExportRoot -File -Recurse) {
        $relative = $file.FullName.Substring($ExportRoot.Length).TrimStart('\', '/')
        $destination = Assert-Within (Join-Path $WebRoot $relative) $WebRoot
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $destination -Force
    }
    Write-Host "Packaged production files copied to $WebRoot. Prior generated files are retained in $backupRoot."
}
Write-Host "Story build packaged: $ExportRoot"
Write-Host "Build identity: $BuildId ; source revision: $SourceCommit"
if ($Publish) {
    if (-not $PublishMessage) { $PublishMessage = $Ticket + ": publish " + $BuildId }
    $GeneratedPaths = @(
        "web",
        "outputs/AshenOathTheRoadBetweenCrowns/runtime_pack_manifest.json",
        "outputs/AshenOathTheRoadBetweenCrowns/runtime_pack_candidates.json",
        "outputs/AshenOathTheRoadBetweenCrowns/data/localization/en.json",
        "outputs/AshenOathTheRoadBetweenCrowns/story_score_manifest.json",
        "outputs/AshenOathTheRoadBetweenCrowns/assets_external/animations/AnimationLibrary_Godot_Opening.tres",
        "outputs/AshenOathTheRoadBetweenCrowns/assets_external/audio/story_score"
    )
    if ($BuildVoices) {
        $GeneratedPaths += @(
            "outputs/AshenOathTheRoadBetweenCrowns/voice_production_manifest.json",
            "outputs/AshenOathTheRoadBetweenCrowns/assets_external/audio/voices/story",
            "outputs/AshenOathTheRoadBetweenCrowns/docs/audio"
        )
    }
    & (Join-Path $PSScriptRoot "publish_living_road.ps1") -Ticket $Ticket -Message $PublishMessage -CommitPaths (@($GeneratedPaths + $PublishPaths | Select-Object -Unique)) -PythonPath $PythonPath -DevelopmentBranch $DevelopmentBranch
} else {
    Write-Host "Packaging completed; publication was not requested."
}
Write-Host "No gameplay, browser QA or benchmark was run. Publication, when requested, pushes Git; the remote Vercel build is not awaited or verified."
} finally {
    if ($IsWindowsHost) {
        [AshenOathBuildPower]::SetThreadExecutionState([uint32]2147483648) | Out-Null
    }
}
