# CI optimization report

Baseline is `4d6c4f1` on `development`. I read the README, the pull request template, all six workflow files, and the repository commands and configuration they use. The checkout contains no AGENTS.md, separate CI documentation, or local composite actions at the baseline.

## Restart checklist

- [x] Inventory the workflows and collect public job timings.
- [ ] Implement path gates and preserve pull request results.
- [ ] Reduce duplicate runs and setup time, then add job timeouts.
- [ ] Validate workflows and verify the change scenarios and local commands.
- [ ] Complete the savings estimate and owner handoff.

After a restart, read this checklist and `git log --oneline` before resuming.

## Baseline inventory

Timings are median job execution time in seconds, measured from the job's `started_at` and `completed_at`. The unauthenticated public Actions API returned the latest 30 runs. I queried each active workflow's job timings, including failed jobs, and excluded the retired Deno Deploy workflow. These are elapsed runner minutes, before billing rounding. [Public Actions history](https://api.github.com/repos/ubiquity/keygen.ubq.fi/actions/runs?per_page=30)

| Workflow | Baseline triggers | Job and runner | Verification or output | Median (range, sample size) |
| --- | --- | --- | --- | --- |
| Build | All pushes, pull requests, manual | `build`, Ubuntu 22.04 | Installs Deno dependencies, bundles the TypeScript and CSS with esbuild, uploads the `static` artifact | 10.5 s / 0.18 min (9–13 s, 8) |
| Cloudflare Deploy | Push to `development`, manual | `deploy`, Ubuntu latest | Installs Bun and Deno dependencies, then builds and deploys the `static` Worker assets if deployment is configured | 12 s / 0.20 min (10–38 s, 3). The two successful samples skipped the deployment steps. |
| Conventional Commits | All pushes | `Conventional Commits`, Ubuntu latest | Checks the last message in the push payload against the upstream Conventional Commits rule | 27 s / 0.45 min (22–27 s, 7) |
| Spell Check | All pushes | `Check for spelling errors`, Ubuntu latest | Installs with Yarn and runs the repository's cspell command across the tree with its configured ignores and dictionaries | 25 s / 0.42 min (19–28 s, 7) |
| Knip-reporter | Completion of Knip | `knip-reporter`, Ubuntu latest | Downloads the Knip failure artifact and posts PR findings and annotations | 25 s / 0.42 min (24–26 s, 2). The latest sample came from a successful Knip run and failed on the missing artifact. |
| Knip | Pull requests | `run-knip`, Ubuntu latest | Analyzes unused files, dependencies and exports, and uploads a JSON report and PR number on failure | 31 s / 0.52 min (31 s, 1) |

All six workflows have one Linux job at baseline. None is scheduled or uses a matrix. There is no configured test runner or test suite. Knip and the esbuild bundle analyze dependency graphs, so those commands run in full when relevant paths change.
