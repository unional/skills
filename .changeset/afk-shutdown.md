---
"unional-skills": minor
---

Add the `afk-shutdown` skill: `/afk-shutdown` hands the session to the agent while you are away. It finishes the work without asking, parks what only you can decide, writes a report to `~/afk-reports/`, and shuts the computer down when nothing is left. It keeps the machine awake while it works, when several sessions run it, the last one to finish does the shutdown, and it waits while another agent session, of any harness, is still busy (it asks `cyberlegion` for each unit's activity, and falls back to `cyber-mux` for each pane's agent status).
