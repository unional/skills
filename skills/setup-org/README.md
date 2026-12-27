# Set Up an Org

Turns a newly created GitHub organization into one that matches the cyberuni house: a public `.github` repo with the org profile and default community health files; a public `community` repo that holds the org Discussions; an org Project; the org description and homepage; and logo candidates.

## When to use

- "Set up the org" / "set up the new org" right after the owner creates it
- "Add a `.github` repo" / "add an org profile"
- "Make an org logo"

## What it does

Copies `cyber-uni/.github` rather than writing the files fresh, leaving out its logo and workflows, renames the org, and rewrites the profile from the org's decision record. The org's purpose decides whether the contributing guide assumes pnpm and whether the logo uses the cyber-* frame, and the owner chooses the support channel: Discussions or a chat server. Then it creates the `.github` and `community` repos, turns on Discussions in `community`, checks which security settings are already on, sets the org metadata, and creates a Project. A repo that needs CI or a release calls the shared workflows in `repobuddy/.github`.

For the logo it draws three or four glyph candidates and renders them as 512px light and dark PNGs plus a 16px contact sheet. The owner picks one and uploads it: GitHub has no API for org avatars, or for the org's discussion source, so the skill hands those back as a list. The owner also grants `gh` the `project` and `admin:org` scopes.

## Install

```bash
npx skills add unional/skills --skill setup-org
```

Or install every skill in this repo as one universal plugin, which works on Claude Code, Cursor, Codex, and GitHub Copilot CLI: <https://github.com/unional/skills#installation>
