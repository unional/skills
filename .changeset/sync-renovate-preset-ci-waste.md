---
"unional-skills": patch
---

`apply-repo-baseline`'s canonical `assets/renovate-preset.json` now matches the published preset's CI-waste cuts: `rebaseWhen: "automerging"`, weekly lockfile and major schedules, a pin on `@biomejs/biome`, and TypeScript major approval. The skill explains that automerge PRs still rebase when behind, while non-automerge PRs are not rebased on every base move.
