# Ashen Oath Deployment Policy

Current policy: `vercel-git-256mib-v1`, approved 2026-10-25.

The canonical numeric policy is
`outputs/AshenOathTheRoadBetweenCrowns/data/deployment_policy.json`.
Packaging tools, generated manifests and current release checks consume it.

- Complete deployed `web/`, including its release manifest: strictly below
  268,435,456 bytes (256 MiB); warning at 209,715,200 bytes (200 MiB).
- Each committed file: strictly below 104,857,600 bytes (100 MiB).
- The aggregate ceiling is an internal working budget, not a Vercel guarantee.
  Only successfully delivered candidate sizes are recorded as verified.
- Source uploads, encoded deployment bytes, decoded resources, initial-download
  dependencies, process memory and monthly transfer are separate quantities.
- Vercel Hobby remains unchanged. No paid services, migration or loss of content,
  population, visual quality or performance requirements is authorized.

## Publication

Updated by the user's 2026-10-27 instruction: Git-triggered automatic production.

Use the existing `ashenoath` project, `web` output and Git integration. On Mint,
follow the [direct-to-main workflow](DEPLOYMENT_WORKFLOW.md#linux-mint) with the
same package and fast-forward safeguards. The Windows publisher uses
`codex/masterpiece-rebuild` in `D:\Projects\AshenOath`.

1. Package the production preset locally; validate the exact committed files.
2. Push development; Vercel creates its preview automatically.
3. Advance `main` without discarding concurrent work and push the same commit.
4. Vercel builds and assigns the production domain automatically on success.

Auto-assignment of production domains is enabled. No manual CLI upload, duplicate
deployment, preview/staged HTTP gate, remote-build polling or promotion is part of
the default publisher. Vercel serves the locally exported `web/`; it does not
compile Godot. Protected previews remain protected; credentials never enter
source, logs or URLs. Cloud merges into `main` also go live after a successful build.

Local package completeness, hashes, sizes and safe Git ancestry remain pre-push
safeguards. Failed provider builds do not constitute successful deployment.
Keep the previous production deployment available for rollback; no force push
or history rewrite. This workflow does not claim unperformed runtime acceptance.
Existing artifact policy labels and historical staged receipts retain the
metadata under which they were built; current receipts record the actual delivery method.

## Evidence and limits

Gameplay, browser QA, listening and performance acceptance remain user-owned.
Compilation, package checks, HTTP identity and user acceptance are separate.
HTTP inspection does not execute the game.

Hobby includes 100 GB fast data transfer per month, independently of this package
budget, and is restricted to personal/noncommercial use. Receipts do not invent
usage readings when account usage has not been measured.

Historical reports retain their original limits. This policy supersedes older
milestone-only instructions and universal 100 MiB assertions for new packages;
it does not retroactively change historical acceptance.

References: https://vercel.com/docs/limits,
https://vercel.com/docs/git,
https://vercel.com/docs/deployments/promoting-a-deployment,
https://vercel.com/docs/plans/hobby.
