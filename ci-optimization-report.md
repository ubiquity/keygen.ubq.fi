# CI optimization report

Baseline is `4d6c4f1` on `development`. I read the README, the pull request template, all six workflow files, and the repository commands and configuration they use. The checkout contains no AGENTS.md, separate CI documentation, or local composite actions at the baseline.

## Restart checklist

- [x] Inventory the workflows and collect public job timings.
- [x] Implement path gates and preserve pull request results.
- [x] Reduce duplicate runs and setup time, then add job timeouts.
- [x] Validate workflows and verify the change scenarios and local commands.
- [x] Complete the savings estimate and owner handoff.

After a restart, read this checklist and `git log --oneline` before resuming.

## Baseline inventory

Timings are median job execution time in seconds, measured from the job's `started_at` and `completed_at`. The unauthenticated public Actions API returned the latest 30 runs. I queried each active workflow's job timings, including failed jobs, and excluded the retired Deno Deploy workflow. These are elapsed runner minutes, before billing rounding. [Public Actions history](https://api.github.com/repos/ubiquity/keygen.ubq.fi/actions/runs?per_page=30)

| Workflow | Baseline triggers | Job and runner | Verification or output | Median (range, sample size) |
| --- | --- | --- | --- | --- |
| Build | All pushes, pull requests, manual | `build`, Ubuntu 22.04 | Installs Deno dependencies, bundles the TypeScript and CSS with esbuild, uploads the `static` artifact | 10.5 s / 0.18 min (9–13 s, 8) |
| Cloudflare Deploy | Push to `development`, manual | `deploy`, Ubuntu latest | Installs Bun and Deno dependencies, then builds and deploys the `static` Worker assets if deployment is configured | 12 s / 0.20 min (10–38 s, 3). The two successful samples skipped the deployment steps. |
| Conventional Commits | All pushes | `Conventional Commits`, Ubuntu latest | Checks the last message in the push payload against the upstream Conventional Commits rule | 27 s / 0.45 min (22–27 s, 7) |
| Spell Check | All pushes | `Check for spelling errors`, Ubuntu latest | Installs with Yarn and runs the repository's cspell glob with its configured ignores and dictionaries | 25 s / 0.42 min (19–28 s, 7) |
| Knip-reporter | Completion of Knip | `knip-reporter`, Ubuntu latest | Downloads the Knip failure artifact and posts PR findings and annotations | 25 s / 0.42 min (24–26 s, 2). The latest sample came from a successful Knip run and failed on the missing artifact. |
| Knip | Pull requests | `run-knip`, Ubuntu latest | Analyzes unused files, dependencies and exports, and uploads a JSON report and PR number on failure | 31 s / 0.52 min (31 s, 1) |

All six workflows have one Linux job at baseline. None is scheduled or uses a matrix. There is no configured test runner or test suite. Knip and the esbuild bundle analyze dependency graphs, so those commands run in full when relevant paths change.

## Gating and check names

- **Build and Knip** start on every pull request, including drafts. Each runs an inexpensive classifier with full Git history and compares the PR head to its merge base using a NUL-delimited `git diff --name-only`. Renames are compared as a deletion and an addition. Both jobs skip their expensive work when every changed path is `README.md`, `ci-optimization-report.md`, `.github/pull_request_template.md`, or Markdown under `docs/`. Workflow and helper edits, lockfiles, runtime versions, shared configuration, static assets, and unknown paths run both checks. Missing or ambiguous Git history triggers full verification.
- **Build on pushes** starts on `development` and tags. A `development` push compares the event's before and after commits inside the existing job, so a documentation-only push reports a check result without starting a second runner or producing a redundant artifact. Tags and manual runs always perform the full build and upload the `static` artifact.
- **Cloudflare Deploy** skips pushes to `development` confined to the README, CI report, or PR template. Its native filter lists these three exact files so a diff capped by GitHub at 300 files cannot be filled entirely with ignored documentation paths. All other changed paths and manual runs use the existing installation, build, and deployment steps. A single concurrency group prevents a newer run from cancelling an active deployment. [GitHub path filter and diff rules](https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions#git-diff-comparisons)
- **Knip-reporter** uses a runner only when the PR's Knip workflow fails. It consumes the existing JSON artifact and retains the PR comment and annotation check. The bundled reporter reads JSON in this mode, so it needs the checkout for package-manager detection and can omit the project install. [Pinned reporter implementation](https://github.com/ubiquity/knip-reporter/blob/3026e146207a9bfea5188030bae2d46ec62eb85d/src/tasks/knip.ts)
- **Spell Check and Conventional Commits** retain their push triggers. The spell check runs its existing full command so a follow-up push still reports a typo from an earlier PR commit. The commit check reads the latest message directly from the push event with the same accepted types, normalization and exceptions. It needs neither a checkout nor a dependency install. [Previous commit-message rule](https://github.com/ubiquity/action-conventional-commits/blob/b35d0804a7c274a295a55ae4c388429d1f1a7fce/src/isValidCommitMesage.ts)

The existing check names are `build`, `deploy`, `Conventional Commits`, `Check for spelling errors`, `knip-reporter`, `run-knip`, and `knip-reporter-annotations-check`. They all keep their names. The two additional checks are `Build changes` and `Knip changes`.

### Example change sets

Both classifier jobs run in all three PR examples. Spell Check and Conventional Commits run on the corresponding repository branch push in all three cases. The deploy column describes the same changes reaching `development`.

| Changed paths | PR `build` | `development` build | PR `run-knip` | `knip-reporter` | `deploy` |
| --- | --- | --- | --- | --- | --- |
| Docs only, `README.md` | Skipped, check reported | Check reports, build and upload skipped | Skipped, check reported | Skipped | Skipped by push trigger |
| One source area, `static/scripts/key-generator/keygen.ts` | Full build and upload | Full build and upload | Full Knip | Runs if Knip fails | Runs |
| Workflow file, `.github/workflows/build.yml` | Full build and upload | Full build and upload | Full Knip | Runs if Knip fails | Runs |

### Runner and dependency changes

Superseded runs cancel by PR or ref for Build, Knip, Spell Check, and Conventional Commits. Verification uses standard Ubuntu runners with job limits of 3–5 minutes. The deployment gets 15 minutes of headroom for the external publish. Checkouts use depth one wherever a diff is unnecessary and disable credential persistence.

Knip and Spell Check restore Yarn's package cache keyed by `yarn.lock` and still install and run their original checks. The build and deploy commands rebuild their artifacts each time they run. Public job steps recorded 2 seconds for Deno installation and 2 seconds for the combined Bun and Deno installation. Local cold caches were about 160 MiB each for Bun and Deno, so their transfer would compete with a very short install. Keeping those installs cold avoids adding cache overhead. [Build job steps](https://api.github.com/repos/ubiquity/keygen.ubq.fi/actions/runs/41354507818/jobs) · [Cloudflare job steps](https://api.github.com/repos/ubiquity/keygen.ubq.fi/actions/runs/38306135627/jobs)

## Validation

- `actionlint .github/workflows/*.yml` with actionlint 1.7.12 exited 0 with empty output for all six workflows. `shellcheck .github/scripts/changed-inputs.sh` and `git diff --check` also passed. [Official actionlint release](https://github.com/rhysd/actionlint/releases/tag/v1.7.12)
- PyYAML parsed all six files. Structural checks verified the existing names, job timeouts, PR triggers without path filters, and the deployment and reporter conditions.
- Temporary Git histories verified docs-only PR and push ranges, a source change, a workflow change, lockfile and runtime changes, source renames, documentation renames, unusual path names, empty diffs, and fallback for a new branch or missing history. A docs-only PR remained docs-only when its base advanced independently with a source change.
- The inline Conventional Commits step passed 12 synthetic push cases covering valid and invalid latest messages, scope and breaking changes, the four exceptions, and empty pushes.
- With Node 20.10.0 and Yarn 1.22.22, `yarn install --frozen-lockfile`, `yarn install`, the Knip command, and `yarn format:cspell` passed. An unused file made Knip fail and emit the expected JSON finding. An intentional typo made cspell fail.
- With Deno 2.9.8 and Bun 1.4.0, the Build and Cloudflare install and build sequences passed locally. Both produced the same eight bundled files under `static/out`, with byte-identical output. Live Cloudflare deployment and PR comment delivery were outside local verification.

## Estimated savings and owner actions

A successful source PR updated by one same-repository push previously used about **129 runner-seconds** across the duplicate Build, PR Knip, push spelling and commit checks, and the reporter. Allowing 5 seconds for each classifier and 6 seconds for the replacement commit check gives about **83 runner-seconds**, or **0.8 runner-minutes saved per source PR**. For a docs-only PR, build and Knip work also skip, giving about **41 runner-seconds**, or **1.5 runner-minutes saved**. These estimates exclude cancellation, cache savings, and savings on the later merge push.

At five PRs per month, that is about **4–7.5 elapsed runner-minutes saved per month**. Public history shows two PRs opened in the twelve months ending December 7, 2026, which projects to about **0.13–0.25 runner-minutes saved per month** at that cadence. On plans that round partial job minutes up, one same-repository source PR is estimated at six jobs both before and after, and a docs-only PR falls from six to four jobs. On fork PRs, where push checks are absent in the base repository, the equivalent counts are three to four for source and three to two for docs. Standard GitHub-hosted runners for this public repository use free minutes. [Public PR history](https://api.github.com/repos/ubiquity/keygen.ubq.fi/pulls?state=all&per_page=30) · [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions)

**Owner actions** — the existing branch protection check names, secrets, and repository settings require zero changes.
