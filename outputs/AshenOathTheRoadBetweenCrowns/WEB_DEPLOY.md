# Web Packaging and Publication

## One Source-Aligned Candidate

Build locally on D: using Godot 4.6.3 and the existing `Web Browser` production
preset. Compile the declared `Runtime Pack` presets, synchronize their identities
with `tools/sync_runtime_pack_manifest.py`, and export with those same manifests.
Base content belongs in the root pack. External packs live under `packs/`.
Never delete a required pack to meet a budget.

Use `tools/build_web_runtime_manifest.py` to generate transport metadata and
the native staging input, then `--check-existing` to check the final directory.
`tools/verify_web_export.py` checks completeness. Keep logs and disposable builds
outside the source root in existing D: release/scratch directories. Do not overwrite
historical receipts to make a new candidate appear certified.

`data/deployment_policy.json` owns the budget: strictly less than 268,435,456
deployed bytes, warning at 209,715,200 bytes. Count every deployed file, including
engine, packs, artwork and manifests. Individual Git files stay below 104,857,600
bytes. This is an internal ceiling, not a blanket Vercel hosting guarantee. Keep
transfer bytes, decoded content and runtime memory separate; no content removal
or quality reduction to fit.

## Lossless packing

Install the build dependencies in `tools/requirements-web-packaging.txt`.
After exporting and compacting resources, run
`python tools/optimize_web_resources.py <source.pck> <new-staged.pck>`
on each staged pack before hashing. Keep the smaller verified transport.
The tool preserves Godot's native block format and compares the decoded
resource bytes. It only re-encodes lossless WebP textures and their mip levels
when every channel, including RGB behind transparency, remains identical.

Recompute external pack sizes and hashes before embedding the runtime
manifest in the root. Update the root length in the shell before producing
the final release manifest. Keep imported textures and exported scenes
with their import or remap files when changing owners. Compare the complete
directory and the Balanced and Quality startup closures separately.

Fresh Greyfen requests the square performances after first control. The
optional prologue also depends on the square for Bram's mare. Continue
and road travel require the later field sketches and story props, including
when a journey returns to Greyfen. Opening still owns the shared bakery coin.

## The lossless delivery stage

The production input is a complete Godot 4.6.3 export or the previous complete
release with an export of every changed script. Keep all staging, cache,
profile and compiler directories on D: outside the checkout. Use Python 3.12
with `tools/requirements-web-packaging.txt`. Build the small decoder with Zig
0.13.0 and the original zstandard 0.23.0 source distribution from PyPI. The
compiler checks the archive SHA-256 and ships the included BSD notice.

```powershell
python tools/build_delivery_decoder.py $Zig $ZstdSource $DecoderDir
python tools/assemble_web_delivery.py $OriginalWeb $Stage $DecoderDir --cache $PackCache --script-pack $ScriptPack --godot $Godot
python tools/build_web_runtime_manifest.py --check-existing "$Stage/web"
python tools/verify_web_export.py "$Stage/web" --compile-with-godot $Godot
```

Use a fresh stage directory for each build and the candidate inventory matching
the input release. For a script-only update, export the changed scripts to
`$ScriptPack` with Godot's Web export settings and include their remaps. For a
full native export, omit `--script-pack`. A change to scenes, assets or game
data requires a fresh native input. Keep the standard native pack stage and
the final delivery stage separate. The latter transforms mesh buffers,
animation tracks and token streams reversibly, shares identical ranges, and
compares a multiset of all decoded files, including repeated paths. Reimported
terrain mip levels and outfit patches must match the original pixels.

On the Web, a worker reconstructs independently bounded chunks. The release
inventory records the committed file, the HTTP-decoded envelope and the native
GDPC size and digest. Cache Storage holds verified native packs. The menu
background and the native menu texture share a single lossless WebP payload.
To open a checked-in pack in a build tool, use
`delivery_release.decoded_pck(path)` before `parse_archive`. Gzip alone only
removes the HTTP layer.

A new Web journey requests the Reed Choir, Bracken and the shared Greyfen
close-ups once Kael has control. Conversations recheck the displayed speaker
and reach before continuing. Greyfen saves and road returns still request
the full destination set. The reference data, WebP, decoder, engine and both
manifests count toward the cold-opening receipt. Each preset must stay below
60 MiB and the complete directory below 180 MiB for this deliverable. This
does not predict first-control time or peak memory.

The output includes the exact `web/` directory, a sibling
`runtime_pack_candidates.json` and a size receipt. Commit the matching
project-side candidates and runtime manifest with the Web bundle. Preserve
the previous release commit as a rollback point.

## Git Owns Deployment

The repository's `vercel.json` supplies static build/output and response headers.
Synchronize the exact candidate to repository-level `web/`, commit source and
generated identities, push the current integration branch, then advance `main` without
force-pushing or discarding concurrent changes. Existing Vercel Git integration
builds and publishes automatically from `main`.

The 2026-10-27 cleanup remains on development because its recorded integration
and strict-asset checks are red; the candidate and failures remain available for
review without promoting production.

Use explicit Git commit paths. The older `tools/publish_living_road.ps1`
workflow is limited to its named branches and legacy packaging format. No duplicate
`vercel --prod`, CLI static upload or manual promotion. A Git push does not prove
provider deployment completion. Preserve the production origin for browser saves.

Keep the content-addressed engine paths, Brotli on engine-br, gzip on packs, JavaScript/WASM MIME
types, immutable engine caching and root/pack invalidation from existing config.
Never publish credentials or local saves. Runtime startup, Continue, audio,
transitions and actual phone input require separate acceptance.
