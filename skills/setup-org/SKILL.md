---
name: setup-org
description: "Set up a new GitHub organization in the cyberuni house style — a public .github repo with the org profile and community health files; a public community repo that holds the org Discussions; an org Project; org description and homepage; and logo candidates rendered as light and dark PNG avatars for the owner to pick. Use when asked to 'set up the org', 'set up the new org', 'add a .github repo', 'add an org profile', 'make an org logo', or right after the owner creates an org through the web UI."
---

# Set Up an Org

Turns an empty GitHub organization into one that matches the house: a profile page, default community health files every repo inherits, a `community` repo for Discussions, a place to track work, and a logo.

The reference is [`cyber-uni/.github`](https://github.com/cyber-uni/.github). Copy from it, do not write these files fresh. [`toge-studio/.github`](https://github.com/toge-studio/.github) is the worked example for an org that ships no packages.

The new org gets **no workflows of its own**. A repo that needs CI or a release calls the shared workflows in [`repobuddy/.github`](https://github.com/repobuddy/.github) at `@v2` directly.

## When to use

- The owner created an org in the web UI and it has no repos, profile, or avatar
- An existing house org has no `.github` repo

Not for: moving a repo into the org (**transfer-repo-to-org**), or repo-level settings such as rulesets, merge queue, and security toggles (**apply-repo-baseline**).

## What the owner does, and what you do

GitHub has no API for three of the steps. Plan for them from the start and list them in the report, so the owner gets one list instead of discovering them.

| Step | Who | Why |
| --- | --- | --- |
| Create the org on GitHub, and on npm if it publishes packages | owner | web UI only; npm needs an interactive login |
| Grant `gh` the scopes (Step 4) | owner | interactive login |
| Pick the logo | owner | taste; you draw candidates, never choose |
| Upload the avatar | owner | no API |
| Set the org discussion source | owner | **Settings → Discussions**; no API |
| Members, billing, security settings | owner | not part of this skill |
| Everything else below | you | `gh` |

Get explicit authorization for the public steps: creating a public repo and pushing to it are visible at once. A harness permission check may refuse `gh repo create --public` even when the owner authorized it; stop and report it rather than routing around it.

## Step 1 — Read the org's purpose and ask what depends on it

Find what the org is for before you write a word of its profile. For a house org there is a decision record (for `cyberuni-agent`, cyber-civitas decision 0006). The profile, description, project, and glyph all come from it. If there is none, ask the owner for one sentence of purpose.

The purpose decides two things later:

| Question | Yes | No |
| --- | --- | --- |
| Does the org publish Node packages or agent plugins? | keep the reference's pnpm contributing guide, pull request checklist, and bug report fields | take those three from `toge-studio/.github`, which assumes no language or package manager |
| Is the org part of the cyber-* family? | the logo uses the cyber-* frame | the logo does not (Step 5) |

Then ask the owner **which support channel** takes questions: the org's Discussions, or a chat server such as Discord. Do not assume either; `cyber-uni` uses Discord and `toge-studio` uses Discussions.

## Step 2 — Build the `.github` repo from the reference

Export the reference's tree, not its history, without its logo, its workflows, and what only serves them:

```bash
mkdir <scratch>/<org>-github
git -C <reference-clone> archive HEAD -- . \
  ':(exclude)brand' \
  ':(exclude).github/workflows' ':(exclude).github/actions' ':(exclude).github/renovate.json' \
  ':(exclude)workflow-templates' ':(exclude)test' \
  | tar -x -C <scratch>/<org>-github
```

Then change only what names the old org or does not fit the new one:

| Path | Change |
| --- | --- |
| `profile/README.md` | rewrite from Step 1: what the org ships, one table if it ships more than one thing, one **Read more** link |
| `README.md` | the org name; drop the **Workflows** and **Versioning** sections; say that repos call `repobuddy/.github` at `@v2`; keep in **Organization setup** only the lines that apply to this org. Mark each *Done* or *Not yet* from what you check, not from the reference or from the org being new (see **Check the security settings** in Step 3) |
| `AGENTS.md` | the org name; drop **The glyph** section and everything about workflows, actions, and tests |
| `.github/CONTRIBUTING.md`, `pull_request_template.md`, `ISSUE_TEMPLATE/bug_report.yml` | per Step 1 |
| `.github/SUPPORT.md`, `SECURITY.md`, `ISSUE_TEMPLATE/config.yml` | point questions at the chosen channel. Discussions is `https://github.com/<org>/community/discussions`. Replace or drop the reference's docs-site links |
| `.github/CODE_OF_CONDUCT.md` | the enforcement contact: the chat link, or `@unional` when the channel is Discussions, which is public |

Keep everything else verbatim: the rest of the code of conduct, the feature request form, the comments that record why a line exists. `FUNDING.yml` stays `ko_fi: unional`.

Check before committing:

```bash
grep -rn -i -E 'cyber-uni|discord' .   # expect only deliberate links
```

Check every link in `profile/README.md` with `curl -o /dev/null -w '%{http_code}'`. A decision record may be merged but not yet deployed. The `community` links resolve only after Step 3.

## Step 3 — Create the two repos

Both repos are new and empty, so the initial commits go straight to `main`. From the `.github` tree:

```bash
git init -b main && git add -A && git commit -s -m "feat: org profile and community health files"
gh repo create <org>/.github --public \
  --description "<org> organization profile and community health files" \
  --source . --remote origin --push
```

The repo must be **public**: GitHub reads the profile and the default health files only from a public `.github`. **Do not cut a tag**: it holds nothing that a caller pins.

Discussions live in a separate public repo, `<org>/community`, and stay off in `.github`. Permission to moderate org discussions comes from the source repo, so a `.github` source would give every moderator write access to the org's profile and policies.

Copy the `README.md` of [`cyber-uni/community`](https://github.com/cyber-uni/community) (chat channel) or [`toge-studio/community`](https://github.com/toge-studio/community) (Discussions) into a second directory, rename the org and its links, then:

```bash
git init -b main && git add -A && git commit -s -m "docs: add the community README"
gh repo create <org>/community --public \
  --description "Discussions for the <org> organization" \
  --source . --remote origin --push
gh repo edit <org>/community --enable-discussions
```

The owner then sets `community` as the organization's discussion source. Changing the source later [does not move existing threads](https://docs.github.com/en/organizations/managing-organization-settings/enabling-or-disabling-github-discussions-for-an-organization), so if the org already has threads in another repo, ask the owner before you move the source.

### Check the security settings

A new org is not a blank one: GitHub's default security configuration can turn CodeQL and private vulnerability reporting on for the repos you just created. Check before you mark either line:

```bash
gh api orgs/<org>/code-security/configurations/defaults
gh api repos/<org>/.github/private-vulnerability-reporting        # {"enabled": true}
gh api repos/<org>/.github/code-scanning/default-setup -q .state  # configured
```

Mark a setting *Done* only when the public repo shows it on, then commit and push the `README.md` change. On the free plan these cover public repositories only, so say "public repositories" on the line, not "every repository".

## Step 4 — Org metadata and Project

Setting the org description takes the `admin:org` scope, and `gh project` takes `project`. Ask the owner to run this once, in their own interactive terminal:

```bash
gh auth refresh -h github.com -s project,admin:org
```

Then:

```bash
gh api -X PATCH orgs/<org> -f description="<one sentence from Step 1>" -f blog="<homepage>"
gh project create --owner <org> --title "<org>"
gh project edit <n> --owner <org> --description "<what the project tracks>"
```

The homepage is the site that documents the org's work today, even if it lives under another org. A homepage that 404s is worse than none. Projects start private; leave them so.

`PATCH orgs/<org>` also needs the token's user to be an org owner. `admin:org` is broad; in the report, tell the owner they can drop it with `gh auth refresh -h github.com -r admin:org`.

## Step 5 — Draw logo candidates

For an org outside the cyber-* family, skip the frame rules in the next paragraph: the mark is the org's own. The glyph, render, and commit rules below still apply.

For a cyber-* org, follow the cyber-* icon system, `docs/design/icon-system.md` in `cyberuni/cyber-mux`: the two frame paths copied verbatim, a glyph in the 32..96 slot, at least 5 units of clearance from the frame, monochrome. The **Icon** paragraph in Step 4 of this plugin's `website.init` reference (`references/website.init.md`) has the short version.

How to choose a glyph (precedent: the civitas glyph study, § The glyph in `cyber-civitas.github.io/AGENTS.md`):

- Draw 3 or 4 candidates. Each names what the org is, literally. No metaphor that needs a caption.
- Include the carried-over mark, if the decision record names one, as candidate A.
- Reject on sight anything that reads as something else at 16px: a ring reads as a spinner, a hub with spokes reads as a drone, thin detail fills in.

Render each candidate as a 512px PNG on both grounds, plus one contact sheet at 128, 32 and 16px so the owner can judge the favicon sizes. Headless Chrome is enough; no SVG library is needed:

```bash
# light: ink #10111a on #ffffff; dark: ink #f7f8f8 on #10111a
printf '<html><body style="margin:0;background:%s"><img src="%s" width="512" height="512" style="display:block"></body></html>' "$bg" "$svg" > page.html
google-chrome --headless=new --hide-scrollbars --window-size=512,512 --screenshot="$out" "file://$PWD/page.html"
```

Look at the contact sheet yourself before reporting it, and redraw any candidate that fails the 16px test.

Do not commit candidates to the `.github` repo: once public, removing them is a deletion. Save them somewhere durable outside it and give the paths in the report. After the owner picks, commit the chosen SVG pair and both PNGs under `brand/` in the `.github` repo, and the owner uploads `brand/org-avatar-light.png` (or dark) as the avatar. Add the logo to the `.github` `README.md`.

## Step 6 — Report

One report, with:

1. The `.github` and `community` repo URLs and their commits
2. The Project URL
3. The org description and homepage as set
4. The logo candidates: label, what each glyph draws, and the path of each render and the contact sheet
5. The owner's list: pick the logo and upload it, set the discussion source to `community`, drop `admin:org`, and each *Not yet* line from the README
