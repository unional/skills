# Brief: bump __PKG__ to __VERSION__ in __REPO__

Return address: `__OPERATOR__`, the Operator session that holds this order. If `__OPERATOR__` resolves to no live unit, report to `operator` instead. Report on this brief's thread (your unit id) with `cyberlegion mail send --to __OPERATOR__ --thread <your unit id>`.

## Why

The owner is moving every package they own to `__PKG__@__VERSION__`. The fleet goes leaf-first, so packages further up get the freshly released versions of the lower ones.

Released in this sweep: __RELEASED__

Known breaks in __VERSION__: __BREAKS__

## Work

1. Branch off the latest `origin/<default>`. Do not reuse an old local branch.
2. In every `package.json` (all workspaces, templates and test cases, but not `node_modules`), set `__PKG__` to `__VERSION__`. Keep the repo's range style.
3. Bump every dependency on the owner's packages to its latest npm version (the registry document at `https://registry.npmjs.org/<pkg>`, read directly because `npm view` can lag). Keep the range style.
4. Lift the minimum-release-age gate for `__PKG__` and for any freshly released owned package the install needs (`repobuddy:min-release-age`). Prefer an auto-expiring exemption, and never turn the gate off globally. Many repos already exempt first-party packages.
5. Reinstall so the lockfile updates. Fix what the new version breaks. Avoid adding a new runtime dependency where an inline change works, since the publish gate blocks them. Run the repo's full verify.
6. For published packages that list a bumped package in `dependencies` or `peerDependencies`, add a patch changeset (`buddy-changesets:changesets`), or follow the repo's release convention. Private packages get no changeset.
7. Commit using conventional commits, push, and open a PR.

## Worker contract

You meet every check under Done when before you report done. You give evidence for each check in the report. When a check cannot pass, or a step needs a decision this brief does not give you, you report blocked and say which check and why. You do not guess.

## Done when

Each check passes or fails. Report each one by its ID with its evidence: the command you ran and its result, or the PR and its CI state. A check with no evidence counts as failed, and a report that lacks one is not done.

- **D1.** Every `package.json` outside `node_modules` that names `__PKG__` sets it to `__VERSION__`. Evidence: the search you ran over the repo's `package.json` files and its output.
- **D2.** Every dependency on the owner's packages is at its latest npm version, read from the registry document. Evidence: each bumped package with the version the registry gave.
- **D3.** The lockfile is updated by a reinstall, and no minimum-release-age gate was turned off globally. Evidence: the install command and its exit status, and each exemption added.
- **D4.** The repo's full verify passes on the branch. Evidence: the verify command and its exit status.
- **D5.** Each published package that lists a bumped package in `dependencies` or `peerDependencies` has a patch changeset, or the repo's own release convention is followed. Evidence: each changeset file, or the convention used.
- **D6.** A PR is open from a branch off the latest `origin/<default>`, and its CI is green, or the repo runs no PR checks. Evidence: the PR URL and its check state (`gh pr checks <pr>`).

## Watch

- **Never merge** the PR or any release PR. The Operator merges and releases.
- Report done with D1 to D6 and their evidence, plus how the repo releases. Report blocked with the check that cannot pass and why. Also report any break not listed above.
- When told trunk moved: rebase, adapt, re-verify, push, and report again with fresh evidence. Stay alive after reporting.
