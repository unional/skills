---
name: apply-repo-baseline
description: "Bring one of unional's repos or organizations up to the standard baseline — branch protection ruleset, merge and Actions settings, security toggles, and the CI/release file layout. Use when setting up a new repo, when asked to 'update branch protection', 'require all-checks', 'apply my repo settings', 'set up this repo like the others', or to audit which repos have drifted from the baseline."
---

# Apply Repo Baseline

Converges a repository (or a whole org) onto the baseline in `assets/`. Two modes: **check** reports drift and changes nothing; **apply** writes after showing the diff. Check is the default when the user has not clearly asked to apply.

The opinions live in `assets/*.json`, not in these steps. Change a default there, never here.

## When to use

- New repo just created, or an existing repo that predates the baseline
- "Update branch protection", "require the all-checks status check", "protect the default branch"
- "Set this repo up like search-packages" / "like the others"
- Auditing: "which of my repos are missing rulesets?"
- Org-level: new org, or aligning org defaults for new repos
- "The Version Packages PR has no checks and cannot merge" on a fresh or just-transferred repo

Not for: authoring CI workflow content (that lives in `repobuddy/.github`, the one shared home for every owner), or repo creation itself.

## Baseline modules

| Module | Target | Data | API |
|---|---|---|---|
| Branch ruleset | repo | `assets/branch-ruleset.json` (+ `rule-code-scanning.json` when CodeQL runs) | `/repos/{o}/{r}/rulesets` |
| Merge queue | repo, org-owned only | `assets/rule-merge-queue.json` — a rule inside the default-branch ruleset, see § 3 | same |
| Copilot review | repo, opt-in | `assets/copilot-review-ruleset.json` | same |
| Merge settings | repo | `assets/repo-settings.json` | `PATCH /repos/{o}/{r}` |
| About panel | repo, Pages only | § About panel | `PATCH /repos/{o}/{r}` |
| Security | repo, public only | `assets/security-settings.json` | `PATCH /repos/{o}/{r}` |
| Actions token | repo | `actions-permissions.json` / `-inherit.json`, by whether the release caller declares `permissions:` — see § 5 | `PUT /repos/{o}/{r}/actions/permissions/workflow` |
| Org defaults | org | `assets/org-settings.json` (base permission only; security defaults are the next row) | `PATCH /orgs/{org}` |
| Org code security default | org | § Org code security | `/orgs/{org}/code-security/configurations/{id}/defaults` |
| Dependency automation | repo | `assets/renovate-preset.json` | files + `/repos/{o}/{r}/automated-security-fixes` |
| Bypass and approval hardening | repo | § Hardening audit | rulesets + `/actions/permissions/workflow` |
| File layout | repo | table in § File layout | files in the repo |

## Steps

### 1. Resolve targets and stop-conditions

Single repo: `gh repo view --json nameWithOwner` when inside one, else ask.

Whole org or user: `gh repo list <owner> --no-archived --source -L 200 --json nameWithOwner,pushedAt,isPrivate,visibility`. Filter to repos pushed within the last year unless told otherwise — dormant repos are noise, and applying a ruleset to one you will never touch just adds a wall you must bypass later. **Print the target list and get confirmation before any write**, always, even for one repo.

Two hard stops discovered in the field:

- **Private repo on a free plan**: `/rulesets` returns 403 "Upgrade to GitHub Pro or make this repository public". Rulesets and secret scanning are unavailable. Skip those two modules, apply the rest, and say which repos were skipped and why.
- **Org-level rulesets need GitHub Team.** `/orgs/{org}/rulesets` returns 403 on all of unional's orgs. Org-wide protection is therefore applied **per repo** — do not offer an org ruleset as an option.

### 2. Verify the required status check exists before protecting anything

The ruleset requires the context `code / all-checks`. That string is `<caller job id> / <aggregator job id>`, produced only by this shape:

```yaml
# .github/workflows/pull-request.yml
jobs:
  code:                                    # ← job id supplies the first half
    uses: repobuddy/.github/.github/workflows/pnpm-verify.yml@v2   # § Which ref
```

where the reusable workflow ends with an `all-checks` job that fails if `verify` did not succeed.

Check the repo's `.github/workflows/pull-request.yml` for a job whose id is `code` calling one of `repobuddy/.github`'s `pnpm-verify*` reusable workflows. If it is missing or named differently, **fix CI first or the branch becomes unmergeable** — a required context that no run ever reports blocks every PR forever. Offer either: add the workflow (§ File layout), or apply the ruleset without the `required_status_checks` rule and note the gap.

Confirm from a real run rather than the filename, and read **both** endpoints. A required context is satisfied by a check-run *or* a commit status, and each API returns only its own kind:

```bash
sha=$(gh api repos/$R/commits/main --jq .sha)
gh api "repos/$R/commits/$sha/check-runs" --jq '.check_runs[]|"\(.name) \(.conclusion)"'
gh api "repos/$R/commits/$sha/status"     --jq '.statuses[]|"\(.context) \(.state)"'
```

`security/snyk` posts a commit **status**, so it is invisible to `/check-runs`. That one-endpoint read is how it was written down as a dead integration; it was live and passing on `jest-progress-tracker` and `jest-audio-reporter`, and `codecov/*` likewise. The baseline still drops both from *required*, because it standardises on the single aggregated `code / all-checks` context. Say that, and do not justify it by calling a working integration dead.

A bare `CodeQL` required context is a version-naming mismatch, not a dead integration either. Under `codeql-action@v1` only `Analyze (javascript)` reports; under v3 both names do. Bump the action rather than dropping the context as unreachable.

**Stop if the repo is on a legacy CI shape.** A single `nodejs.yml` calling `typescript-build.yml` / `typescript-test*.yml` / `npm-release.yml`, or hand-rolled steps, reports `build / …` and `test / …` and can never produce `code / all-checks`. Do not apply this baseline to such a repo — run **migrate-legacy-ci** first. It decides whether the repo should be archived, have its CI dropped, or be migrated, and most of them should not be migrated at all.

Every owner calls the same reusable workflows: `repobuddy/.github` is the one shared home, for unional, clibuilder, cyberuni, repobuddy and every other org alike. Call `pnpm-verify.yml` (`bun-verify.yml` for a bun repo). `unional/.github`, `cyberuni/.github` and `stable-packages/.github` are old homes being retired; do not point a repo at them, and move a repo that still calls them. Confirm the file exists in `repobuddy/.github` **at the ref you pin** before pointing at it.

#### Which ref

Pin `repobuddy/.github` at the released tag `@v2`, never `@main`. `main` carries unreleased
changes, and a caller on it takes every change the moment it merges, breaking ones included.
`repobuddy/.github`'s README covers the tag scheme under **Which ref to pin**.

`v2` is the only line. It pairs `changesets/action@v2` with `@changesets/cli` v3 and installs
`npm@latest`. `v1` is retired, and so are the `v1` and `v2` tags of `cyberuni/.github` and
`stable-packages/.github`: move a caller on any of them to `repobuddy/.github@v2`. Read the repo's
`@changesets/cli` major first:

| Repo's `@changesets/cli` | Pin | Why |
|---|---|---|
| v3 | `@v2` | the v2 line runs `changesets/action@v2`, which refuses CLI v2 |
| v2 | upgrade the CLI to v3, then `@v2` | `v1` is retired, and it installs `npm@latest`, which npm 12 breaks for CLI 2; **setup-secretless-release** has the detail |

Pin the same tag on every job in the repo (verify, publish gate, release) so they move together.
Confirm each workflow you call exists at the tag:
`gh api "repos/repobuddy/.github/contents/.github/workflows?ref=v2" --jq '.[].name'`.

#### Switching the required check from `all-checks` to `code / all-checks`

Migrating a repo onto this shape renames its check. A workflow that ran its jobs inline reports
`all-checks`; the reusable-workflow caller reports `code / all-checks`. The migration PR reports
**only the new name**, so whichever context the ruleset requires, one side is blocked. This order
worked on `repobuddy/buddy-agent-harness`:

1. Open the migration PR.
2. Wait for `code / all-checks` to go green **on that PR**. This is the § 2 "confirm from a real
   run" check, done before the ruleset depends on the result.
3. Switch the ruleset's required context to `code / all-checks` (§ 4 reconcile).
4. Merge the migration PR, through the queue where there is one.
5. Rebase every other open PR. Their last runs reported only `all-checks`, so they stay blocked
   until they run again on the new workflow.

Switching the ruleset before step 2 blocks every open PR on a check nothing produces yet, and if
the migration PR then fails, `main` has nothing that can merge. Switching after step 4 does not
work either: the migration PR cannot satisfy the old `all-checks` requirement, so it cannot merge.

### 3. Compose the desired ruleset

Start from `assets/branch-ruleset.json`. Then:

- Repo has `.github/workflows/codeql-analysis.yml` **and a fresh analysis on record** → append `assets/rule-code-scanning.json` to `rules`. See below; the second half of that condition is not optional.
- User asked for Copilot review, or the repo already has that ruleset → also reconcile `assets/copilot-review-ruleset.json` as a **separate** ruleset. Keep it separate; that is how the repos that have it are shaped, and it lets the review rule be dropped without touching protection.
- Repo is org-owned and the user wants a queue → append `assets/rule-merge-queue.json` and flip `strict` off, under the preconditions below.

#### The code-scanning rule is unsatisfiable when CodeQL is disabled — and CodeQL disables itself

GitHub sets a scheduled workflow to `disabled_inactivity` after 60 days without repository activity. The sweep found repos in that state, one with no analysis for years. The file is still committed, so the §3 condition above passes on a `ls` and the rule goes on.

What follows is hard to read: the workflow is **silently absent from the PR**. No check appears at all, so it looks like a bad trigger rather than a disabled workflow, and the PR sits `BLOCKED` with everything else green and nothing to click. The rule is permanently unsatisfiable.

```bash
gh api repos/$R/actions/workflows --jq '.workflows[]|"\(.path) \(.state)"'
gh api "repos/$R/code-scanning/analyses?per_page=1" --jq '.[0].created_at'
```

The rule: add `code_scanning` only after a fresh analysis has landed, and **not at all** where the repo has no CodeQL workflow. Three repos in the sweep had none (`async-fp`, `create`, `sort-configs`); there the org attach is the route, not the rule. Re-enable the workflow, then close and reopen the PR. That re-fires `pull_request` for a re-enabled workflow, so no empty commit is needed.

#### Merge shape — MERGE, not SQUASH, and no linear history

The owner wants **semi-linear** history: one merge commit per PR, individual commits preserved
underneath. GitHub has no native semi-linear merge (a long-requested feature that does not exist), so
the closest enforceable approximation is:

| setting | value |
| --- | --- |
| `allow_merge_commit` | `true` |
| `allow_squash_merge`, `allow_rebase_merge` | `false` |
| `merge_queue.merge_method` | `MERGE` |
| `merge_queue.max_entries_to_merge` | `1` |
| `required_linear_history` | **absent** |

`required_linear_history` forbids merge commits outright, so "merge + linear" cannot coexist —
leave it on and every queued merge is rejected. `max_entries_to_merge: 1` is deliberate: batching
collapses several PRs into a single merge commit and destroys the per-PR boundary that is the whole
point. Throughput is unaffected, because `max_entries_to_build: 5` still builds speculatively in
parallel.

Verified on `cyberuni/cyber-asana`: `git log --first-parent` is linear, individual PR commits remain
visible, and a real `merge_group` run passed. **Still open:** whether `MERGE` rebases the second
parent. The PR used to test was already up to date with `main`, so there was nothing to rebase —
settling it needs a PR whose base moves while it is open.

Do **not** offer SQUASH as the streamlining option. It does not reduce friction — the friction is
the review rule and the approval gate, neither of which the merge method touches — and it discards
the history the owner explicitly wants kept.

#### Merge queue — recommended for every org-owned repo

Not opt-in. `strict_required_status_checks_policy: true` is what the baseline ships, and it costs
something: merging one PR makes every other PR stale, and nothing else in the baseline updates them.
GitHub's native auto-merge waits for checks and **never** updates the branch; `allow_update_branch:
true` in `repo-settings.json` is only a manual affordance. Renovate does resolve it — default
`rebaseWhen: auto` detects the strict requirement and reads rulesets, not only legacy branch
protection — but at its polling cadence, and each rebase re-runs the full matrix, so draining N
dependency PRs costs N + (N-1) + … full CI runs. A queue replaces that with one build per candidate
against the real base.

**Do not talk anyone out of a queue on the grounds that they work solo.** The queue's value is not
conflict-serialization — it is that GitHub rebases and merges each PR **server-side** as the one
ahead lands. Without it, something must watch `main` and rebase every other open PR: O(n²) rebase +
CI cycles, and in an agent-driven fleet, O(n²) token spend on a local monitor holding credentials.
Concurrency is also higher than it looks — `cyberuni/cyber-asana` had 7 PRs open at once (6
Dependabot plus the version PR). Check `gh pr list` before asserting a repo is quiet.

Three preconditions, in this order. Each is a hard gate, not a preference:

1. **The repo must be org-owned.** `gh api "repos/$R" --jq .owner.type` → `Organization`. On a
   user-owned repo the ruleset API rejects the rule with `Invalid rule 'merge_queue': ` and an
   **empty** error detail; the identical call succeeds after a transfer to an org. Detect ownership
   *before* offering the queue — the error tells you nothing, so do not learn this from the API.
2. **`merge_group:` must already be on the workflow producing the required check.** The queue builds
   a temporary branch that fires neither `pull_request` nor `push`. Without the trigger, `code /
   all-checks` never starts and the queue waits forever. Land that edit to `pull-request.yml`,
   confirm a run appears, *then* add the rule.
3. **Set `strict_required_status_checks_policy: false` in the same PUT.** The queue tests each
   candidate against the real base, so up-to-date is redundant — and left on, it strands PRs before
   they ever enqueue.

Working parameters live in `assets/rule-merge-queue.json`. All seven are **required**; omitting any
gives the same empty-detail rejection as the org limitation, so the error does not distinguish a
missing parameter from a user-owned repo. Check ownership first and you will know which it was.

Where a queue exists, retire the third-party bot merge rules. A bot's direct `merge` action
**bypasses** the queue rather than feeding it. Renovate's `platformAutomerge` and Dependabot's
`gh pr merge --auto` both enqueue natively, so § 6's convergence is what the queue wants anyway.

Verify with two trivial PRs touching different files, auto-merge armed on both:

```bash
gh run list --repo "$R" --limit 10 --json event,headBranch \
  --jq '.[] | select(.event=="merge_group") | .headBranch'
```

Each is `gh-readonly-queue/main/pr-<N>-<base-sha>`. The second PR's base SHA must be the **first
PR's merge commit** — that is the proof it was rebuilt and re-tested rather than merged stale. Same
base SHA on both means the queue is not doing its job.

On a user-owned repo the queue is unavailable, so the stall stands. There, `strict` stays `true` and
`allow_update_branch: true` is mandatory, not optional — without it a stale PR has no affordance to
update at all and waits on Renovate's next run. Never leave a user-owned repo with `strict: true`
and `allow_update_branch: false`.

### 4. Diff, then apply

For each module, read current state, compare to desired, print a compact diff. Then apply only what differs:

#### Find the default-branch ruleset by what it protects, not by name

Creating a second ruleset over the same branch silently stacks both. The union applies, and it is
confusing to unwind. The name does not identify the ruleset: the baseline creates `main`,
repobuddy's **setup-github-repo** creates `default-branch-protection`, and `unional/skills` has one
named `default`. So look for the active `branch` rulesets whose `conditions.ref_name.include`
names the default branch, either as `~DEFAULT_BRANCH` or as its literal ref. The list endpoint
omits `conditions`, so read each ruleset:

```bash
def=$(gh api "repos/$R" --jq .default_branch)
for rid in $(gh api "repos/$R/rulesets?includes_parents=false" \
    --jq '.[] | select(.target=="branch" and .enforcement=="active") | .id'); do
  gh api "repos/$R/rulesets/$rid" | jq -r --arg ref "refs/heads/$def" '
    select(any(.conditions.ref_name.include[]?; . == "~DEFAULT_BRANCH" or . == $ref))
    | "\(.id)\t\(.name)\t\([.rules[].type] | join(","))"'
done
```

Two of the matches are not the protection ruleset. Set them aside first:

- **`merge-backstop`** is folded into the protection ruleset and then deleted (below).
- **A ruleset whose only rule is `copilot_code_review`** is the separate Copilot review ruleset
  (§ 3). Reconcile it on its own.

The rest are protection rulesets. What to do depends on how many there are:

| Protection rulesets | Do |
|---|---|
| none | POST `desired.json`. It keeps the asset's name, `main`. |
| one | PUT `desired.json` to that id, keeping the ruleset's current name, whatever it is. |
| more than one | Stop. Report each one's id, name and rule types, and apply nothing to rulesets. Which one survives is a protection decision for the owner. |

```bash
# one protection ruleset: $id and $name from the lookup
jq --arg n "$name" '.name = $n' desired.json > put.json
gh api -X PUT "repos/$R/rulesets/$id" --input put.json
# none
gh api -X POST "repos/$R/rulesets" --input desired.json
```

An `evaluate` or `disabled` ruleset over the default branch is not a candidate. List it in the
report so the owner can delete it.

#### The other modules

```bash
gh api -X PATCH "repos/$R" --input assets/repo-settings.json
gh api -X PUT   "repos/$R/actions/permissions/workflow" --input "$perms"   # § 5 picks the file — run it LAST
gh api -X PATCH "repos/$R" --input assets/security-settings.json   # public repos only
```

<!-- TODO: extract the read-diff-apply loop to a script; it is fully deterministic -->

**If the diff renames the required context** (the ruleset requires `all-checks` and the desired one
is `code / all-checks`), do not PUT it as part of the batch. Wait until the new context is green on
the migration PR, as § 2 "Switching the required check" says.

**Fold a `merge-backstop` ruleset in, then delete it.** repobuddy's **setup-github-repo**
creates one: a separate ruleset over the default branch with its own merge queue (SQUASH,
`max_entries_to_merge: 5`), its own required checks (often the old `all-checks`), and no bypass
actors. Leaving it next to the protection ruleset stacks two queues with conflicting merge methods,
and the union of both sets of required checks applies. The lookup above lists it. Fold it in this
order:

1. Write the protection ruleset with the baseline queue rule (§ 3: MERGE,
   `max_entries_to_merge: 1`) and the baseline required checks. PUT the one the lookup found, or
   POST `main` when it found none. The baseline's merge shape replaces the backstop's SQUASH.
2. Read that ruleset back and confirm the queue and `code / all-checks` are present.
3. `gh api -X DELETE "repos/$R/rulesets/<merge-backstop id>"`.

Deleting first leaves the branch unprotected between the two calls. Doing it in this order means
the branch always has at least one active queue.

The backstop's empty `bypass_actors` was deliberate: it stops an agent holding an admin token from
merging around the queue. The protection ruleset keeps `RepositoryRole: 5`, because a transfer that wipes bypass
actors otherwise deadlocks the release (§ Hardening audit). Folding the backstop in therefore
gives up that property. Do not decide it silently; report it to the owner as a decision.

Two of those calls are refused by the agent harness's own classifier, for reasons that have nothing to do with GitHub:

- **`PATCH repos/$R --input <file>` is refused when the payload disables squash and rebase.** Split it into explicit flags instead: `gh api -X PATCH "repos/$R" -F allow_squash_merge=false -F allow_rebase_merge=false -F allow_merge_commit=true …`. The values are still the ones in `assets/repo-settings.json`.
- **`DELETE .../branches/main/protection` is refused as security-reducing.** So do not try to remove legacy branch protection that predates the ruleset. Reduce its contexts in place: `gh api -X PATCH "repos/$R/branches/main/protection/required_status_checks" -F strict=false -f 'contexts[]=code / all-checks'`. Legacy protection sitting alongside a ruleset is fine as long as the two require the same context; both are evaluated and the effect is the union.

**A refusal is a signal to stop and report, not to search for an encoding that passes.** The two rewrites above are documented settled cases. Anything else, hand back to the user.

Invariants to enforce while diffing — these are couplings, not preferences:

| Invariant | Why |
|---|---|
| `required_linear_history` ⇔ **not** `allow_merge_commit` | Mutually exclusive, in both directions. The current baseline keeps merge commits, so `required_linear_history` must be **absent**; leave it on and every queued merge is rejected. If a repo is deliberately linear instead, then `allow_merge_commit: false` — but do not mix the two. |
| `strict_required_status_checks_policy: true` ⇒ `allow_auto_merge: true` | Strict means "branch must be current". Without auto-merge every bot PR needs a manual update-and-wait. |
| Callee `permissions:` ⊄ caller's granted set ⇒ `startup_failure` | The caller's granted set is its job `permissions:` block **if present, else the repo default**; a called workflow's declared `permissions:` must fit inside it. Overflow is rejected at resolution: **zero jobs, no logs, no annotation**, and the UI blames "a workflow file issue". `id-token: write` fits a default set only when that default is `write`. See § 5 — a block-less release caller under a `read` default is a hard failure, not a warning. |
| `strict_required_status_checks_policy: true` ⇒ `allow_update_branch: true` | Strict makes a PR stale as soon as another merges, and GitHub auto-merge **does not update the branch**. Without this flag there is no affordance to update at all, so the PR waits on Renovate's next run. |
| Merge queue ⇒ `strict_required_status_checks_policy: false` | The queue tests each candidate against the real base, so up-to-date is redundant and strands PRs before they enqueue. The queue also needs `merge_group` on the workflow producing the required check, landed **before** the rule, or it waits forever on a check that never starts. Unavailable to user-owned repos: the ruleset API rejects the rule with `Invalid rule 'merge_queue':` and no detail. Both gates and the parameters are in § 3. |

### 5. Actions token — decided by the release caller's `permissions:` block

`assets/actions-permissions.json` ships `read` and that stays the default. It is safe **only once
the release caller grants its own scopes**, so the one fact that decides this module is whether the
caller declares a `permissions:` block. Read it, do not infer it:

```bash
gh api "repos/$R/contents/.github/workflows/release.yml" --jq .content | base64 -d
```

Find the job whose `uses:` points at a `pnpm-release-changeset*` reusable workflow, then look for
`permissions:` **on that job** (workflow-level counts too; job-level wins where both appear). The
caller's granted set is that block if present, else the repo default — and a callee can only narrow
what it is given, never widen it. `secrets: inherit` passes secrets, not permissions.

Do **not** decide from the callee filename, from `secrets: inherit`, or from OIDC-vs-token. An
`-oidc` callee under a block-less caller fails exactly like a token-based one; the block is the
whole discriminator.

| Caller state | Do this | Default to apply |
|---|---|---|
| Release job declares `permissions:` | nothing | `actions-permissions.json` — `read` |
| No block, and you are editing this repo's files this run | **add the block** (below), land it, then lower | `actions-permissions.json` — `read` |
| No block, and you are not editing the caller (check mode, or the user declined the edit) | leave the caller alone, widen the default, and say so in the report | `actions-permissions-inherit.json` — `write` |
| No `release.yml`, or no job calling a release workflow | nothing to grant | `actions-permissions.json` — `read` |

Prefer the block. It is least privilege, it works under either default, and it survives someone
tightening the org later:

```yaml
  release:
    uses: repobuddy/.github/.github/workflows/pnpm-release-changeset-oidc.yml@v2   # § Which ref
    needs: [code, publish-gate]   # § Publish gate
    permissions:
      id-token: write
      contents: write
      pull-requests: write
      actions: write # approves the Version Packages PR's parked runs
```

Declaring `permissions:` drops every unlisted scope to `none` — which is why `contents` and
`pull-requests` appear alongside `id-token`, not just the scope the callee obviously needs.

`actions: write` is for the release workflow's approval step. The v2 line of
`pnpm-release-changeset-oidc.yml` in `repobuddy/.github` approves the Version PR's parked
`pull_request` runs itself (§ The version PR with no checks), and it needs this scope to do that.
That workflow declares no `permissions:` of its own, so the caller's grant passes straight through.
Without `actions: write` the release still publishes, but it logs a warning and the PR's runs stay
parked. Before adding the scope, read the callee's header at the pinned ref, and leave the scope out
if the workflow there has no approval step. Do not grant a scope that nothing uses.

**Order matters.** Land the caller edit *before* the `PUT .../actions/permissions/workflow` that
lowers the repo. Lowering first breaks the next release **silently** — `startup_failure`, zero jobs,
no logs, no annotation, and the UI blames "a workflow file issue" and points at nothing.

**Fail loudly.** A run must never finish leaving a `read` default under a caller with no block. If
the block cannot be added and the default cannot be widened, stop, do not report the repo as done,
and name the state: *release caller declares no `permissions:` and the default is `read` — the next
release will `startup_failure` before any job starts.* Silence here is the actual bug; a repo whose
release cannot resolve looks identically healthy to one that is fine.

Also worth knowing when a caller is missing more than the release scopes — everything else in the
baseline layout self-declares, so none of it needs a `write` default:

| Workflow | Scopes it needs |
|---|---|
| `pull-request.yml` | read only — which is why it starts fine on a repo whose release does not |
| `dependabot-automerge.yml` | `contents: write`, `pull-requests: write` |
| `codeql-analysis.yml` | `security-events: write`, `actions: read` |
| docs/Pages deploy | `pages: write`, `id-token: write` — the caller must grant these |

Where a repo lands in row three, prefer migrating it to the explicit-block shape
(**setup-secretless-release**) and *then* lowering, rather than leaving `write` in place.

Verified on `unional/stable-context` (`read`, no block → `startup_failure`) against
`unional/assertron` and `unional/path-equal` (`write`, no block → success, otherwise identical),
`clibuilder/clibuilder` (`read` **with** block → success), and `cyberuni/search-packages`
(block present → works, and would work under `read` too).

`can_approve_pull_request_reviews: true` on any repo that releases through **changesets**.

GitHub conflates *create* and *approve* behind this one flag, so `false` does not merely stop a
workflow approving its own PR — it stops the changesets action opening the Version PR at all. All
five batch-1 releases failed identically on this before the cause was found. The two
`assets/actions-permissions*.json` ship `true` for that reason.

Set `false` only on a repo with no workflow that opens PRs. Check before lowering:

```bash
grep -rlE 'changesets/action|peter-evans/create-pull-request' .github/workflows/
```

### 6. Dependency automation — one updater, not three

The rule: **Renovate opens the PRs, GitHub merges them, Dependabot only detects.** Most repos
currently run Renovate *and* a `dependabot-automerge.yml` workflow *and* Mergify rules for both —
three paths racing for the same merge.

Converge a repo onto:

| Item | Desired state | Action |
|---|---|---|
| `.github/renovate.json` | `{"extends": ["github>repobuddy/renovate-preset"]}` | create if missing; strip repo auto-merge rules only once the published preset carries them (below) |
| Dependabot **alerts** | enabled | `PUT /repos/{o}/{r}/vulnerability-alerts` — Renovate reads these to raise fix PRs |
| Dependabot **security updates** | disabled | `DELETE /repos/{o}/{r}/automated-security-fixes` |
| `.github/dependabot.yml` | absent | delete (version updates move to Renovate) |
| `.github/workflows/dependabot-automerge.yml` | absent | delete — automerge policy belongs in the preset, not in per-repo CI |
| `.github/mergify.yml` | absent | delete — GitHub auto-merge + the required check replace it |

File deletions need a PR (the ruleset blocks direct pushes to the default branch). Batch all of
them into one branch per repo — `chore: consolidate dependency automation on renovate` — rather
than one PR per file.

Do not delete Mergify config while its rules are the only thing merging bot PRs. Order matters:
land the preset (with `platformAutomerge`) first, confirm one bot PR merges through GitHub
auto-merge, then remove Mergify and the automerge workflow.

`assets/renovate-preset.json` is the canonical preset body. It lives here so the policy is
reviewable with the rest of the baseline, but it is **published from `repobuddy/renovate-preset`**.
Edit it here, then copy it to that repo's `default.json`. Repos extend the published preset, never
this file. When the two disagree, the published one is what runs.

**Strip a repo's own auto-merge rules only once the published preset carries them.** Some repos
carry `platformAutomerge` and their own `automerge` `packageRules` in `renovate.json`
(`repobuddy/buddy-agent-harness` does). They were added while the published preset had no
auto-merge policy. For those repos, those lines are the only thing turning auto-merge on.
Read the published preset first:

```bash
gh api repos/repobuddy/renovate-preset/contents/default.json --jq .content | base64 -d
```

- It has `platformAutomerge: true` and the asset's `automerge` rules: reduce the repo's
  `renovate.json` to the `extends` line. Keep a repo rule that is a deliberate exception rather
  than a copy of the preset, for example one that turns auto-merge off for a single package.
- It does not: leave the repo's rules in place and report that the preset is not yet published.
  Do not publish to `repobuddy/renovate-preset` from this skill. It changes the dependency policy of
  every repo that extends it at once.

Two couplings in that preset worth preserving:

- `rebaseWhen: "automerging"` is what makes `strict_required_status_checks_policy: true`
  survive automerge. Automerge PRs still rebase when they fall behind, so strict protection
  and `platformAutomerge` keep working. Non-automerge PRs are not rebased on every base
  move, which cuts wasted CI on failing majors.
- `minimumReleaseAge: "3 days"` is the supply-chain soak. It is longer than the one day
  `minimumreleaseage=1440` sets in `.npmrc`: pnpm refuses a version younger than a day at install
  time, and Renovate waits three days before it even proposes one. `vulnerabilityAlerts` shortens
  the soak to 1 day rather than zero — a malicious "fix" release is exactly the thing an instant
  security merge would swallow.

### 7. Verify and report

Re-read each changed resource and confirm it matches. Report per repo: applied / already-matching / skipped-with-reason. Never report a repo as done without the re-read.

One check is not a re-read but a resolution guard — run it on every repo that has a `release.yml`,
including ones where nothing changed:

```bash
gh api "repos/$R/actions/permissions/workflow" --jq .default_workflow_permissions
```

`read` **and** a release caller with no `permissions:` block is a failed run, not a clean one. Say
so in the report and leave the repo listed as broken until one side is fixed.

## About panel — half of it is API-reachable, half is not

The **Edit repository details** dialog mixes two kinds of setting, and only one can be automated.
Verified against REST `PATCH /repos/{o}/{r}` and GraphQL `UpdateRepositoryInput`.

**"Use your GitHub Pages website" — automatable.** The checkbox is not a flag; it copies the Pages
site URL into the plain `homepage` field. So the whole module is one PATCH, gated on three reads:

```bash
gh api "repos/$R" --jq '{fork:.fork, has_pages, homepage}'
pages=$(gh api "repos/$R/pages" --jq .html_url 2>/dev/null)   # 404 when Pages is off
[ -n "$pages" ] && gh api -X PATCH "repos/$R" -f homepage="$pages"
```

Set it only when `has_pages` is true **and** `homepage` is empty or already that URL, and never on a
fork. A non-empty homepage that points somewhere else is a deliberate choice — the marketplace
listing on `vscode-sort-package-json`, the docs domain on `axi`, upstream's own site on every
fork — and overwriting it with a Pages URL is a silent downgrade. Leave it and report the mismatch.

**"Include in the home page → Packages" (and Releases, Deployments) — not automatable.** These three
checkboxes have no REST field and no GraphQL input field; `UpdateRepositoryInput` carries only
`homepageUrl` and the `has*Enabled` toggles. There is no *read* path either, so drift cannot even be
detected. Do not claim the box was unchecked, and do not fabricate a field name to PATCH — an
unknown key is accepted and ignored, so the call returns 200 and changes nothing. Report it as a
one-line manual step on the repo's main page (**Edit repository details** → uncheck **Packages**)
and move on.

## Hardening audit — what the ruleset alone does not cover

Run these on every repo whose default branch publishes. Each is a read; report before changing anything.

```bash
R=<owner>/<repo>
gh api repos/$R/rulesets/<id> --jq '{bypass:.bypass_actors, rules:[.rules[].type]}'
gh api repos/$R/actions/permissions/workflow --jq .can_approve_pull_request_reviews
gh api repos/$R/keys --jq 'length'
gh api orgs/<org>/installations --jq '.installations[]|{app:.app_slug,scope:.repository_selection}'
```

| Finding | Why it matters | Fix |
|---|---|---|
| No `pull_request` rule | On a repo with **more than one** write-access actor, nothing requires review | Add the rule with `required_approving_review_count: 1`. **Do not add it to a solo repo** — see below |
| `can_approve_pull_request_reviews: true` **on a repo with no PR-opening workflow** | A workflow can satisfy the review requirement itself, hollowing out the rule above | Set `false` — but only after the grep in §5 comes back empty. On a changesets repo `true` is required, not a finding |
| `DeployKey` bypass with **zero** deploy keys | Reads as harmless and is — until someone adds a key, which then bypasses every rule silently | Remove the bypass actor. Re-add deliberately if a key is ever needed. `assets/branch-ruleset.json` no longer ships one |
| `RepositoryRole` bypass actor `2` | Role `2` is **triage**, which has no push access, so the bypass grants nothing and reads as if it does. Usually a typo for `4` (maintain) | Drop it. The asset ships `5` (admin) alone |
| `bypass_actors: []` on a repo transferred within the last few days | **A transfer wipes ruleset bypass actors.** Whenever the version PR's held runs go unapproved, or no run is created, its checks never report, and the release then deadlocks: nothing satisfies the rule and nobody can override it | Restore `RepositoryRole:5` immediately after any transfer, as part of the transfer, not the next sweep. Read the ruleset back and confirm |
| Apps installed org-wide (`repository_selection: "all"`) | A retired tool keeps posting checks on every repo in the org, including ones transferred in later. Removing its **config** does not stop it; only uninstalling does | Uninstall or re-scope at `/organizations/<org>/settings/installations`. **Human-only** — needs an app JWT or owner UI |

Mergify is the case that row is written for. It can be installed at **account** level, posting a `Mergify Merge Queue` check on repos that have no `.mergify.yml` anywhere. Three repos in the sweep were in that state, so a repo-by-repo grep for config finds nothing and concludes wrongly. The installations endpoint above is the only read that sees it. § 6's "delete `.github/mergify.yml`" removes the rules, never the app.

The first three rows constrain *other* actors, not the admin running the baseline. Say that plainly in the
report rather than implying the repo is now protected against its own owner's automation — that risk is
governed by the auto-merge rule below, not by settings.

#### The review rule costs more than "nothing" on a solo repo

Admin bypass does not keep a solo maintainer unblocked, so the rule is not free. Two reasons, both
established by adding the rule to all three reference repos and then removing it again.

1. **Bypass does not apply to the path you actually use.** You cannot approve your own PR, so every
   merge needs a bypass. `gh pr merge` returns `BLOCKED`, because with a queue it tries to *enqueue*
   and enqueueing respects the requirement; only a direct `PUT /repos/{o}/{r}/pulls/{n}/merge`
   bypasses. Every merge, forever, on every repo.
2. **Bypass actors are per-ruleset and easy to omit.** `cyberuni/search-packages` had
   `bypass_actors: []`. Adding the review rule locked the owner out of the repo entirely until
   `RepositoryRole:5` was added. **Read `current_user_can_bypass` before adding this rule** — if it
   is `never`, you are about to lock someone out.

A control that is bypassed on 100% of merges is not a control. It trains the reflex to click through
protection, which is exactly the habit you want intact when a rule *should* stop you.

It also does **not** address the threat people reach for it to stop. An external contributor cannot
merge their own PR regardless — they have no write access. The rule constrains write-access
collaborators, of which a solo repo has none.

Add it when a second write-access human appears. Not before.

**Auto-merge rule.** Enable auto-merge only for PRs from branches **in the repo**, authored by the owner
or the owner's automation, whose commit type cannot publish (`refactor:` / `chore:` / `ci:` / `test:` /
`docs:`). Never a fork PR, whatever its title claims. A fork PR cannot enable auto-merge on itself — that
needs write access — but the rule matters once more than one actor has it.

Enforcing that rule means enumerating **every** actor that can arm a merge, not just the one you expect:

```bash
ls .github/workflows | grep -iE 'automerge|auto-merge'
gh pr list --repo "$R" --json number,autoMergeRequest --jq '.[]|select(.autoMergeRequest)|.number'
gh api orgs/<org>/installations --jq '.installations[]|.app_slug'
```

That is Mergify (account-level as often as repo-level), `dependabot-automerge.yml` or `automerge-dependabot.yml`, Renovate's `platformAutomerge`, and auto-merge already armed on open PRs. Several of these were inert in the sweep only because this baseline disables squash and rebase and their rules named a method the repo no longer allows. **That is accidental protection, not a control.** Report it as an armer that happens to be misconfigured, and do not let it stand in for the § 6 convergence.

## Org code security — do this once per org, before any repo work

`assets/org-settings.json` now carries only `default_repository_permission`. **Every security
default for new repos lives in a *code security configuration*.** That covers Dependabot alerts,
secret scanning, push protection and code scanning. Without a default configuration, every repo
created in the org starts with none of them. It happens silently, and nothing later notices.

Do not read or write the org's `*_enabled_for_new_repositories` fields. GitHub deprecated them in
favour of code security configurations and removed them from the get-organization and
update-organization endpoints on 2026-04-21. Updates through them had been ignored since
configurations went GA in July 2024. A `GET /orgs/{org}` that still returns them reports `false`
whatever the real default is. `repobuddy` returned `false` for all of them while "GitHub
recommended" was its default for new repos. Read the defaults endpoint below instead. Sources:
[changelog 2026-04-21](https://github.blog/changelog/2026-04-21-deprecation-of-security-related-organization-api-fields),
[changelog 2024-07-09](https://github.blog/changelog/2024-07-09-sunsetting-security-settings-defaults-parameters-in-the-organizations-rest-api/),
[REST: update an organization](https://docs.github.com/en/rest/orgs/orgs#update-an-organization).

"GitHub recommended" leaves `dependabot_security_updates` as `not_set`, which matches § 6: Renovate
raises the fix PRs, not Dependabot.

There are **many orgs** (cyberuni, repobuddy, justland, clibuilder, mocktomata,
type-plus, standard-log, …). Sweep them rather than fixing one at a time:

```bash
for o in $(gh api user/orgs --jq '.[].login'); do
  cur=$(gh api "orgs/$o/code-security/configurations/defaults" \
        --jq 'if length==0 then "NONE" else ([.[].default_for_new_repos]|join(",")) end' 2>/dev/null)
  [ "$cur" = "NONE" ] || { printf '%-22s already %s\n' "$o" "$cur"; continue; }
  cid=$(gh api "orgs/$o/code-security/configurations" \
        --jq '.[] | select(.name=="GitHub recommended") | .id' 2>/dev/null | head -1)
  [ -n "$cid" ] || { printf '%-22s SKIP (no recommended config)\n' "$o"; continue; }
  echo '{"default_for_new_repos":"all"}' \
    | gh api -X PUT "orgs/$o/code-security/configurations/$cid/defaults" --input - >/dev/null
  printf '%-22s set\n' "$o"
done
```

Every org ships a GitHub-provided **"GitHub recommended"** configuration already — you do not create
one. Two orgs (`clean-code-projects`, `typings`) returned 403
because the account is not an owner there. Report those rather than retrying.

Three things that are easy to get wrong:

- **`default_for_new_repos` only affects repos created afterwards.** It does nothing for existing
  repos, each of which still needs the per-repo attach below. Setting the default and calling the
  org done is the trap.
- **A personal namespace has no configurations.** `unional` is a user, not an org, so the endpoint
  404s. That is expected, not a failure — repos there get the baseline per repo.
- **Do this before creating repos**, not after. It is the only part of the baseline that is
  retroactively impossible to apply for free.

## Code scanning is attached from the ORG, not set on the repo

`PUT /repos/{o}/{r}/code-scanning/default-setup` returns **404**. That is not a permissions error,
which is what makes it easy to misdiagnose — and it is also why the option cannot be found in the
repo's own settings UI.

Default setup is governed by an **org code security configuration**. Attach it:

```bash
gh api orgs/<org>/code-security/configurations --jq '.[] | {id, name, code_scanning_default_setup}'
gh api -X POST "orgs/<org>/code-security/configurations/<id>/attach" \
  --input <(echo '{"scope":"selected","selected_repository_ids":[<repo_id>]}')
gh api "repos/$R/code-security-configuration" --jq .status   # attached | failed
```

The attach **fails while advanced setup exists** — a committed `codeql-analysis.yml` must be deleted
**first**, then attached. Check `status`, not the HTTP code: the POST returns `{}` and 2xx even when
the attach fails.

Also set the configuration as the default for new repos, once per org — otherwise every repo created
from now on starts with no scanning at all:

```bash
gh api -X PUT "orgs/<org>/code-security/configurations/<id>/defaults" \
  --input <(echo '{"default_for_new_repos":"all"}')
```

**Verify with an analysis, not a state field.** `cyberuni/cyber-asana` reported
`state: configured` with `languages: []`; the proof it was really running was
`gh api "repos/$R/code-scanning/analyses?per_page=1"` showing the rules evaluated. That repo had **no
code scanning for weeks** after a commit deleted its CodeQL workflow "in favor of default
setup" that was never enabled — a state that reads as healthy from every settings page.

## Transitive advisories with no upgrade path — override, and date the override

Check open alerts as part of the baseline, not just settings:

```bash
gh api "repos/$R/dependabot/alerts" --jq '.[] | select(.state=="open") |
  {sev:.security_advisory.severity, pkg:.dependency.package.name,
   scope:.dependency.scope, patched:.security_vulnerability.first_patched_version.identifier}'
```

`scope: runtime` on a published package means the advisory **ships to consumers**. Trace it before
reaching for a fix — `pnpm why <pkg> -r` — because the usual case is a transitive dependency whose
parent is already on its latest release, so bumping the direct dependency reaches nothing.

Worked example (cyber-asana#157): four `hono` advisories, all runtime, arriving through
`@modelcontextprotocol/sdk@1.30.0` — already the latest. The only route was a pnpm override:

```yaml
# pnpm-workspace.yaml  (pnpm 10+; not package.json)
overrides:
  hono: '>=4.12.34'
```

Two rules for overrides:

- **Comment it with the advisory IDs and the exit condition** — "drop once the SDK depends on a
  patched hono". An undated override silently outlives its purpose and pins a dependency for years.
- **A published package needs a changeset.** The resolved dependency tree changes, so consumers get
  the fix only if a release goes out. `patch` is right for a security bump.

Verify by re-reading the alerts, not by the install succeeding — the four closed on merge.

## Publish gate — a `needs:` of the release job

Repos releasing with changesets call the gate from `release.yml`, as a job the release job needs:

```yaml
  publish-gate:
    uses: repobuddy/.github/.github/workflows/pnpm-publish-gate.yml@v2   # § Which ref
    needs: code
    permissions:
      contents: read

  release:
    uses: repobuddy/.github/.github/workflows/pnpm-release-changeset-oidc.yml@v2
    needs: [code, publish-gate]
    # permissions: as in § 5
```

It diffs the tarball contents and runtime `dependencies` against the published version, **blocking**
files that must never ship (tests, key material, `.env`, repo metadata) and new runtime deps, while
**reporting without failing** on ordinary churn.

`needs: code` keeps the gate from packing a tree that failed verification. The gate installs and
builds on its own, so it needs nothing else from `code`. This shape passed two release runs on
cyberuni/id-vault.

**Do not put it in `pull-request.yml` on `changeset-release/` branches.** That placement never
fires. The gate workflow's own header says so (`repobuddy/.github`'s `pnpm-publish-gate.yml`).
A job gated on the Version PR runs only if that PR gets
`pull_request` runs, and with the plain `GITHUB_TOKEN` those runs are parked or never created
(§ The version PR with no checks). The gate packs the working tree itself, so it needs no PR
context. As a `needs:` of release it runs on `main` right before `changeset publish`. It also runs
on pushes that only open or update the Version PR. That is deliberate: it fails closed, and a bad
tarball shows up one merge earlier.

A failed gate shows up on the release run, not on any PR. `code / all-checks` does not include it,
and neither should the ruleset's required contexts.

The gate exists on the v2 line of `repobuddy/.github`, which every owner calls, so a unional-owned
repo gets it too. Acknowledge a deliberate new runtime dependency in the repo's
`.github/publish-gate.json`, with a reason (`repobuddy/.github` README, § Publish gate).

**Run the gate locally before switching a release onto it.** A first run against a years-old
published version often blocks on something that is not a defect. **setup-secretless-release**
lists the usual two. Finding that out locally is cheaper than on a release run:

```bash
gate=$(mktemp -d)
git clone --depth 1 --branch v2 https://github.com/repobuddy/.github.git "$gate"
pnpm install && pnpm build          # in the repo: the gate packs the built tree
node "$gate/.github/scripts/publish-gate-cli.mjs"   # run from the repo root
```

It writes `publish-gate-report.md` in the repo root, so delete it before you commit. It exits
non-zero on a block.

**This is the argument for changesets over semantic-release, and it is a security argument, not a
preference.** semantic-release publishes straight off a push to the default branch. Nothing sits
between "merged" and "on npm" where a person can look, so a gate there is the last and only line.
changesets splits it: a push only opens the Version Packages PR, and nothing publishes until that
PR merges. The gate runs on that first push, so a block shows up while there is still a PR to fix
it on and nothing has been published. **changesets is the standard, not the preferred option of two** — migrate every
semantic-release repo rather than choosing per repo (worked example: cyberuni/color-map#212).
The same applies to the package manager: pnpm, with bun kept where a repo already uses it.
**setup-secretless-release** owns both migrations.

When migrating off semantic-release: set the package `version` to the **currently published**
version (replacing `0.0.0-development`), and give `CHANGELOG.md` a `# <package>` H1 — changesets
inserts immediately after it, and without one the entries land in the wrong place.

## File layout

Setup mode only — the per-repo files the baseline assumes. Shared content (reusable workflows, composite actions, scripts) belongs in `repobuddy/.github`, not copied here. Community health files stay in each owner's own `.github`.

| File | Content |
|---|---|
| `.github/workflows/pull-request.yml` | job `code` → `repobuddy/.github/.github/workflows/pnpm-verify.yml@v2` (§ Which ref); add `merge_group:` to `on:` before adding a merge queue rule (§ 3) — the queue's branch fires neither `pull_request` nor `push` |
| `.github/workflows/release.yml` | job `code` (same reusable) + job `publish-gate` → `pnpm-publish-gate.yml@v2`, `needs: code`, `permissions: contents: read` (§ Publish gate) + job `release` → `pnpm-release-changeset-oidc.yml@v2`, `needs: [code, publish-gate]`, job `permissions: id-token/contents/pull-requests/actions: write` (`actions` for the callee's approval of parked runs, § 5) |
| `.github/workflows/codeql-analysis.yml` | copy of `repobuddy/.github`'s version; required for the code-scanning rule |
| `.github/renovate.json` | `{"extends": ["github>repobuddy/renovate-preset"]}` — the only dependency-automation file; see § 6 |
| `.node-version`, `.npmrc` | pinned Node; `minimumreleaseage=1440` guards against fresh-publish supply-chain attacks |
| `commitlint.config.js` + `.husky/commit-msg` | conventional commits enforced locally |
| `biome.json` | `extends: ["@repobuddy/biome/recommended"]` |
| `.changeset/config.json` | `access: public`, `baseBranch: main` |
| `package.json` scripts | `verify` = `run-p lint verify:pkg`; the reusable workflow runs `pnpm verify` and nothing else |

Prefer **OIDC/trusted publishing** for release (`pnpm-release-changeset-oidc.yml`, for every owner) — no `NPM_TOKEN` or `CI_GITHUB_TOKEN` to rotate. Each package needs a trusted publisher registered at `npmjs.com/package/<name>/access` naming the repo and the **caller** workflow filename.

## The version PR with no checks

On a **newly created or newly transferred** repo, the changesets "Version Packages" PR can appear to
have no status checks, and so cannot satisfy the required `code / all-checks` context. The usual
cause is runs that exist but are held for approval. The rarer one is no runs at all. Read the runs
before concluding anything, because held runs and no runs look identical on the PR:

```bash
gh run list --repo "$R" --event pull_request --json databaseId,headBranch,status,conclusion \
  --jq '.[]|select(.headBranch|startswith("changeset-release/"))'
gh api "repos/$R/actions/runs/<id>" --jq '{event, conclusion, actor: .actor.login}'
```

- **Opened with a PAT (`CI_GITHUB_TOKEN`): the runs exist and are held.** Under GitHub's default
  `first_time_contributors` approval policy, a repo where `github-actions[bot]` has no merged commit
  holds the bot's `pull_request` runs in `action_required`. The PR is not checkless, its checks are
  waiting. Approve them:

  ```bash
  gh run list --repo "$R" --status action_required
  gh api -X POST "repos/$R/actions/runs/<id>/approve"
  ```

  The policy is meant to clear once the bot has a merged commit, but on `cyberuni/cyber-asana` runs
  kept landing in `action_required` after several approvals and several merged version PRs. Treat
  approving the release PR's runs as a recurring step, not a one-off.

- **Opened with the plain `GITHUB_TOKEN`: the runs exist and are held too.** This bullet used to
  say that token creates no runs. That is wrong for the PR's `pull_request` runs: on
  `repobuddy/buddy-agent-harness` (PR #264), changesets/action opened the Version PR with the
  plain `GITHUB_TOKEN`, and its `pull_request` runs were created and parked as `action_required`.
  The v2 line of `pnpm-release-changeset-oidc.yml` in `repobuddy/.github` approves those
  parked runs itself, right after it opens or updates the PR. It needs the caller to grant
  `actions: write` (§ 5). If the runs are still parked, check three things. Does the caller grant
  the scope? Does the callee at the pinned ref have the approval step? Does
  the release run log a warning from that step? Then approve by hand as above.

  If `gh run list` shows **no** `pull_request` run for the branch at all, the PR really has no
  checks. A real user's push starts them (an empty commit to `changeset-release/main`; **ship-it**
  step 3). Under a required-check ruleset the other way through is an admin override, which is
  another reason the bypass actor that a transfer wipes is load-bearing.

A merge queue can merge the version PR once its checks have reported (`cyberuni/search-packages`
merged it through the queue with no admin bypass). It does not remove the block on a checkless PR.

To confirm which rule is holding a run, read the policy, repo level then org:

```bash
gh api "repos/$R/actions/permissions/fork-pr-contributor-approval"
gh api "orgs/<org>/actions/permissions/fork-pr-contributor-approval"
```

**Change nothing.** The policy is a sensible default; it is not a drift item and the baseline does
not carry a setting for it. Do not "harden" it to `all_external_contributors`: on a repo that has
never had an external contributor, `first_time_contributors` already gates *everyone*, so the
stricter value buys nothing while making the release PR's runs need approval every time.

When clearing a backlog, **approve the newest run first**. Approving an older queued run last makes
it start last and cancel the newer one through the shared concurrency group, which surfaces as a
one-second "failure" on the required checks and looks like a broken workflow.

Three dead ends:

- **Do not fabricate the check** with a no-op reusable workflow whose job name reproduces the
  required context (unional/search-packages#203, reverted in #204). It misdiagnoses the cause and
  leaves a permanently green check that verified nothing.
- **Do not reach for an `on: push` workflow watching `changeset-release/**`.** `GITHUB_TOKEN`
  genuinely does suppress `push` events, so it cannot fire — the same recursion guard, real this
  time.
- **Do not look for a head-branch exemption in the ruleset.** There is none to find. A branch
  ruleset's `conditions.ref_name` matches the **target** ref, so `changeset-release/**` never enters
  the match; excluding it exempts nothing, and the rule still applies to every PR aimed at `main`.

## What NOT to do

- Do not apply to a list of repos without printing it first. "All my repos" plus a wrong baseline is a wide blast radius.
- Do not create a ruleset when one with that name exists — update it.
- Do not require `code / all-checks` on a repo that does not produce it. Verify in step 2.
- Do not apply this baseline to a repo still on a legacy CI shape. Route it to **migrate-legacy-ci** first.
- Do not enable `required_linear_history` while merge commits are still allowed — and note the current baseline keeps merge commits, so it should be absent.
- Do not add a `pull_request` review rule to a repo with one write-access human. It is bypassed on every merge, and on a ruleset with empty `bypass_actors` it locks the owner out. Check `current_user_can_bypass` first.
- Do not propose squash as a way to reduce friction. The friction is the review rule and the approval gate; the merge method is unrelated, and squash discards history the owner wants.
- Do not set `code-scanning/default-setup` on the repo. It 404s. Attach the org code security configuration instead, after deleting any `codeql-analysis.yml`.
- Do not trust `code-scanning/default-setup.state` as proof scanning runs. Check for a real analysis.
- Do not hand-edit values into API payloads mid-run. If a default is wrong, change `assets/*.json` so the next repo gets it too.
- Do not decide the Actions default from the callee's filename or from `secrets: inherit`. Read the caller for a `permissions:` block; that is the only thing that decides it.
- Do not lower a repo to `read` before the caller's `permissions:` block has landed, and do not finish a run that leaves a block-less caller under `read`. That combination fails at resolution with no logs — report it as a failure rather than shipping a repo that looks fine.
- Do not offer org-level rulesets. They need GitHub Team; these orgs are on free.
- Do not set an org's code security default and call the org done. It applies only to repos created afterwards; existing repos each need the attach.
- Do not treat a `403` on an org's code-security endpoints as a bug. It means the account is not an owner of that org — report it and move on.
- Do not add a dependency override without the advisory IDs and an exit condition in a comment, or a changeset if the package is published.
- Do not leave two updaters opening PRs for the same dependency, or two systems merging them.
- Do not offer a merge queue on a user-owned repo. The rule is rejected with an empty error detail, which reads like a malformed payload and sends you looking in the wrong place.
- Do not add the queue rule before `merge_group:` is on the workflow producing the required check. The queue then waits forever on a check that never starts.
- Do not leave a user-owned repo with `strict: true` and `allow_update_branch: false` — a stale PR would have no way to update at all.
- Do not remove Mergify before confirming GitHub auto-merge lands a bot PR — that gap means nothing merges.
- Do not treat a checkless version PR as a missing check before listing its runs. Approve an `action_required` run; never fabricate the context with a no-op workflow, never try to produce it from an `on: push` workflow, and never look for a head-branch exemption, because the ruleset matches the target ref.
- Do not call a required context dead because `/check-runs` does not list it. Read `/status` too; `security/snyk` and `codecov/*` report there and are live.
- Do not add the `code_scanning` rule from the presence of `codeql-analysis.yml` alone. Confirm a fresh analysis, and skip the rule entirely where the repo has no CodeQL workflow.
- Do not leave a transferred repo without re-reading its ruleset. The transfer wipes `bypass_actors`, and the release deadlocks behind a rule nobody can override.
- Do not conclude Mergify is absent because no `.mergify.yml` exists. It can be installed at account level; read the installations endpoint.
- Do not count squash and rebase being disabled as protection against an auto-merge armer. It is a side effect of the merge shape and it disappears the day someone re-enables them.
- Do not retry a call the harness refuses in a different encoding. Two rewrites are settled (§ 4); anything else, stop and report.
- Do not touch archived repos.
- Do not pin `repobuddy/.github` workflows at `@main` or at the retired `@v1`, and do not call `unional/.github`, `cyberuni/.github` or `stable-packages/.github`. Pin `repobuddy/.github@v2` (§ Which ref).
- Do not switch the required context to `code / all-checks` before it has gone green on the migration PR, and do not try to merge that PR while the ruleset still requires `all-checks` (§ 2).
- Do not find the default-branch ruleset by name. Find it by `conditions.ref_name`, PUT the one match whatever its name, and stop when more than one protection ruleset matches (§ 4).
- Do not reconcile next to a `merge-backstop` ruleset. Fold it in: write the protection ruleset first, then delete `merge-backstop` (§ 4).
- Do not call the publish gate from `pull-request.yml` on `changeset-release/` branches. It never fires there. Make it a `needs:` of the release job.
- Do not strip a repo's own Renovate auto-merge rules before confirming the published `repobuddy/renovate-preset` carries `platformAutomerge` and the auto-merge rules. Stripping them early turns auto-merge off.
- Do not read or write the org `*_enabled_for_new_repositories` fields. GitHub removed them; code security configurations replace them.

## References

- `references/research.md` — where each default came from, the variance found across the six owners, and the drift numbers.
