# Technical Writer

Plans and writes documentation to one standard: reader tasks first, one page type per page, one home per fact, controlled plain prose, and every external claim backed by a source. It hands back a docs plan, pages, or an edited draft.

## When to use

- Planning or reorganizing a docs site, or documenting a new feature or config file
- A page reads mechanical: it lists keys instead of what they let the reader do
- Writing or revising documentation, READMEs, or skill bodies
- Deciding where a document belongs, or moving, renaming, or splitting a page
- A draft reads as generated and needs its rhythm, filler words, or em dashes fixed
- "Improve the docs", "audit the docs", "this page is too long"
- "This sounds like AI", "humanize this", "remove the em dashes"
- "Where should this be documented"

## What it does

For a docs site, it plans before it writes. It lists reader tasks and the capabilities that serve them, lays them over the existing pages to find gaps, and derives the pages from that list. Each page gets one Diátaxis type: tutorial, how-to, reference, or explanation. Per-key config detail stays in the JSON schema, where editors show it and validators enforce it, and the site links to it.

For each page it settles three questions in order: whether the content earns its place, where it belongs, and how it reads. Placement errors survive editing, which is why they come first.

For placement it looks for a `LOOKUP.DOC.md`, checking the repository root and then `.agents/`. That file holds pointers only: where the authority for each kind of claim lives, and which source files generated tables must match. Most repositories will not have one, and a flat repository does not need one, so the skill infers the homes from the layout and states which it assumed before moving anything.

The prose rules are specific and checkable. One instruction per sentence, instructions under 20 words, active voice, one term per concept, no em dashes in prose you write. A list of tell words gets deleted on sight, and a rhythm pass breaks the flat sentence-length band that marks a generated draft.

For an existing corpus it runs the cheapest probes first: size outliers, duplicated facts, tables that have drifted from the code that defines them, and a grep for the machine signature. Every probe is a prompt for judgment, not a verdict.

## Research

The planning and page-type method borrows from these skills, vetted on 2026-12-18 at the commit named. Method only; no prose rules were taken.

- [Timonwa/writing-skills](https://github.com/Timonwa/writing-skills) `docs-planning` (f1f7c56): task inventory, before-and-after task order, gap analysis.
- [Roritharr/diataxis-skill](https://github.com/Roritharr/diataxis-skill) (1eae441): signal table, title test, symptom-to-fix table.
- [DouglasNeuroInformatics/diataxis-skill](https://github.com/DouglasNeuroInformatics/diataxis-skill) (6c99ba1): classify boundary genres by form, confirm no fact dropped after a split.
- [jetteim/diataxis-documentation-skill](https://github.com/jetteim/diataxis-documentation-skill) (e844999): navigation by reader need, a blurry boundary as a prompt rather than an automatic split.

The four page types and the two classifying questions come from [Diátaxis](https://diataxis.fr/).

## Install

```bash
npx skills add unional/skills --skill technical-writer
```

Or install every skill in this repo as one universal plugin, which works on Claude Code, Cursor, Codex, and GitHub Copilot CLI: <https://github.com/unional/skills#installation>
