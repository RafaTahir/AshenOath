# Ashen Oath Deployment Workflow

`source -> local production export -> committed web/ -> Git push -> Vercel automatic build/publication`

## Current configuration

- Repository: `RafaTahir/AshenOath`; development: `codex/masterpiece-rebuild`.
- Vercel project: `ashenoath`; production branch: `main`; output: `web`.
- Remote build: `echo "Static Godot build"`; no Godot compilation in Vercel.
- Production: `https://ashenoath.vercel.app/`; automatic domain assignment on.
- Budget and boundaries: [DEPLOYMENT_POLICY.md](DEPLOYMENT_POLICY.md).

## Linux Mint

Cinnamon mounts the project filesystem at login. Open **AshenOath Terminal**
for a shell in the primary checkout with the project's tool and state paths
set. The AshenOath entries in the application menu also open Codex, Godot and
Blender with the workspace ready to use.

The primary checkout is `/media/linux/AshenOath-Mint/AshenOath` on `main`,
tracking `origin/main`.
The x86_64 Mint setup uses Git 2.43.0 at `/usr/bin/git` and Python 3.12.3 with
Pillow at `/usr/bin/python3`. Godot 4.6.3-stable, PowerShell 7.6.6 and Blender
5.2.3 LTS are on the project terminal's PATH. The Blender launcher uses
software OpenGL on the Intel HD 4000. Art utilities that need Pillow and
NumPy can use `$ASHENOATH_ROOT/tools/venvs/art/bin/python`.

Run the following from the root of a checkout of current `origin/main`. For a
rehearsal, use a fresh isolated checkout on the external volume because the
exporter also writes runtime manifests, presets and derivatives to its source
tree.

```bash
project=outputs/AshenOathTheRoadBetweenCrowns
candidate=".release-gate/mint-$(date -u +%Y%m%dT%H%M%SZ)"
pwsh -NoProfile -File "$project/tools/build_story_release.ps1" \
    -GodotPath "$(command -v godot)" -PythonPath /usr/bin/python3 \
    -OutputDirectory "$candidate" -SkipWebCopy -ReuseCommittedAssets
```

The release builder now writes `package-integrity.json` beside the export.
It compiles the entry scripts from the decoded root before mounting any
regional archives, then compiles the packaged scripts in an isolated directory.
It rejects a missing script, a missing dependency or a discrepancy between
the embedded and external pack manifests. The compiler does not instantiate
a world. For an existing trusted export, run this step independently with
`python3 "$project/tools/verify_web_export.py" "$candidate/export" --compile-with-godot "$(command -v godot)"`.
Reserve room beside the export for the decoded archives.

On the Windows build machine, work from D:. The two release scripts use the
Godot 4.6.3 and embedded Python 3.12.10 installations under `D:/Tools`.
Compiler scratch files and editor data use the candidate directory under
`.release-gate`. The Mint command above supplies its own executable paths.

The Windows handoff is the historical reference at 59 files, 181,519,640 bytes
and 43.976 seconds to cold first control on the reference PC.

For a player-visible release, run the owning asset pipeline for changed art or
audio, omit `-ReuseCommittedAssets` when its inputs have changed, and omit
`-SkipWebCopy` to produce the matching `web/` package. Fetch `origin` again
before publishing. If `main` advanced, integrate it and rebuild any affected
packs. Commit the intended source, required derivatives and matching `web/`
and push directly to `origin/main`. Documentation-only changes can go straight
to `main`.

The Mint path in `tools/publish_living_road.ps1` retains package checks and the
publication receipt for ticketed releases. It uses the existing Git integration
from local `main`. Authenticate this laptop's GitHub account with repository
write access before pushing. A completed push awaits Vercel publication.

## Build and publish on Windows

Keep the Windows checkout, project tools, build output and temporary project files on D:.
Use `outputs/AshenOathTheRoadBetweenCrowns/tools/build_story_release.ps1` for
necessary production compilation. It does not launch gameplay.
Use a fresh output directory under `.release-gate`; preserve previous artifacts.

For code-only releases, `-ReuseCommittedAssets` requires production ancestry and
identical committed/local asset, authoring, palette, animation and compiler inputs
against fetched `origin/main`. Any difference rejects reuse and requires the full
asset build. It retains committed derivatives instead of regenerating unrelated
Blender/audio resources. Terrain and every script-bearing pack are rebuilt; the
isolated exported actor/resource check, ownership, hashes and size gates remain.
The output's `asset-reuse.json` records scope and baseline. Reuse is not new visual
acceptance and never permits reusing old code-bearing packs.

Publish with `tools/publish_living_road.ps1 -Ticket ... -Message ... -CommitPaths ...`
from the canonical project. Supply explicit source/generated paths; unrelated
staged and untracked work is preserved. The Windows publisher checks the local
Vercel project link against the production project.

When the canonical checkout contains unrelated work, `-AllowRegisteredWorktree`
permits an isolated D: worktree of that same repository. The publisher checks its
shared Git directory and registered worktree identity; all branch, project,
package and fast-forward guards still apply. Other directories remain rejected.

The publisher uses existing automatic domain assignment, binds commit/package identity,
pushes development, rechecks main's ancestry, then pushes main. Vercel owns the
builds and automatic production publication. There is no CLI upload, polling,
preview/staged HTTP gate or manual promotion. A completed push is recorded as
`git_push_complete_awaiting_vercel`, not a fabricated verified/live result.

Receipts: `.release-gate/living-road/<ticket>-<UTC>/publication.json`.
They record the submitted commit, build ID, package sizes/hashes, previous live
deployment and separate user acceptance. Provider completion remains unverified
unless it is actually observed; historical HTTP evidence is preserved unchanged.

## Failure and resumption

Do not rebuild/recommit an unchanged candidate after a transport failure.
The normal path uses `tools/vercel_git_release.py bind` with
`--receipt <absolute receipt path>`. Do not recommit/rebuild a candidate to retry
a failed push. The older `setup`, `preview`, `production` and `promote` actions
remain for explicitly requested historical staged recovery, not normal publication.

Normal fast-forward protections and static package rejection remain. Vercel
reports provider failures; do not label them successful. Runtime testing stays
user-owned. Deployment protection is not disabled.

If public delivery fails, an explicitly requested rollback may use the recorded
previous production deployment, not a destructive Git reset. Retain automatic
assignment for the user's Git-driven workflow unless explicitly instructed otherwise.

## Cache and saves

Keep `vercel.json` headers/rewrites: gzip PCK/WASM/engine script delivery,
immutable content-addressed engine and pack URLs, and revalidated mutable roots.
Changing a pack regenerates its identity; policy changes do not clear saves or
preferences. Never upload QA exports, credentials, archives or import caches.

Larger packages require a successful Git-triggered deployment. Only an actually observed delivered size
is proven, not the entire 256 MiB ceiling. No padding is added to prove capacity.

Runtime acceptance remains user-owned: launch, Continue, transitions, input,
audio, visuals and phones. No game/browser tests are part of publication.
