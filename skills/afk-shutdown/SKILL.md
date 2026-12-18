---
name: afk-shutdown
description: "Finish the session's work while the user is away, then shut the computer down. Use on '/afk-shutdown', 'I'm going to sleep, finish this and turn off the computer', 'finish up and shut down when you're done', or 'take over, I'm off for the night, power off after'."
argument-hint: "[work to finish] [keep on]"
disable-model-invocation: true
---

# AFK, then shut down

The user has left and will not answer until they come back. You take over the session's work, finish all you can
without them, leave a report, and shut the computer down when nothing is left that can move without them.

The arguments may name the work to finish. With no arguments, finish the task this session was already working on.
When the arguments say to keep the computer on ("keep on", "no shutdown"), do every step but the shutdown.

Run the script by its path in this skill's folder: `scripts/afk.sh`. Each of its commands prints one JSON object.

## 1. Start

1. Run `scripts/afk.sh start`. Keep the `id` it prints: every later call needs it. It also keeps the machine from
   sleeping while you work (`awake`: `started` or `running`). When it prints `unavailable`, go on and note it in the
   report.
2. Fix the report's path now, as step 4 names it, with the current time.
3. Reply in one short message: what you will finish, that the computer shuts down when the work is done, and the
   report's path. Do not wait for an answer.

## 2. Work without the user

Being away gives you time, not new authority. Hold to these rules until step 5:

- **Ask nothing.** Never put a question to the user, and never stop to wait for an answer. Where a choice has a
  conventional default, take it and record it in the report as a decision made for the user.
- **Park what only the user can decide.** This includes a change to the task's scope, a pick between designs with no
  clear default, and anything the task left unsettled. Record it with its options, and go on with the work that does
  not depend on it.
- **Do no new outward-facing or irreversible action.** Do not merge, release, publish, force-push, delete branches or
  data, or send anything to a person unless the user authorized that action in this session before going away. Park
  it instead. An action they already authorized, such as "push and open the PR", goes ahead.
- **A denied tool call stays denied.** Do not reach the same result another way. Park it, with the denial.
- **Stop retrying after the third failure.** After three attempts fail the same way, park the item with the last
  error and move on.
- **Wait on external work, such as CI, with the harness's wake-up mechanism, not a tight poll.** Run
  `scripts/afk.sh beat <id>` each time you wake, and at least once an hour while you work, so another afk-shutdown
  session does not take this one for dead.
- **Keep the work on disk.** Leave uncommitted changes where they are. Commit or push only when the user authorized
  it before going away.

## 3. Decide the work is done

The work is done when every item of the task is either finished and verified (tests, checks, or CI pass) or parked
with its reason, and nothing you started is still running: background tasks, subagents, workflows, and watched CI
runs. Wait for each one to finish, or stop the ones you started, before going on. A shutdown kills whatever is
still running.

## 4. Write the report

Write the report to `~/afk-reports/<YYYY-MM-DD>-<HHMM>-<folder>.md`, where `<folder>` is the name of the working
folder. Give each item a label the user can answer by, and write each issue, pull request, or commit as a link.

1. **Done**: each finished item, with how it was verified.
2. **Decisions made for you** (D1, D2, ...): what you chose, and why.
3. **Needs you** (Q1, Q2, ...): each parked item, with its options and the one you recommend.
4. **State left behind**: branches, uncommitted changes, and anything still open, such as a pull request waiting on
   review.
5. **Shutdown**: filled in by step 5.

## 5. Shut down

1. Run `scripts/afk.sh finish <id>`.
2. When it prints `"last": false`, other afk-shutdown sessions are still working, and the last one to finish shuts the
   computer down. Write "left to session `<other id>`" under Shutdown, and skip to the final message.
3. When the user said to keep the computer on, run `scripts/afk.sh release`, write "kept on, as asked" under
   Shutdown, and skip to the final message.
4. Run `scripts/afk.sh agents`. It lists the other agent sessions running, each with its `status` and whether it
   `holds` the shutdown. It asks cyberlegion (2.4.0 or later) for its live units, of any harness, and scans the
   processes for agents outside those units' panes. When cyberlegion is missing or fails, it asks cyber-mux for the
   agent in every multiplexer pane instead; `source` names which one answered. A `working` or `busy` session holds
   the shutdown, and so does an `unknown`
   one, an agent that reports no status. An `idle` or `done` session does not, and neither does a `blocked` or
   `waiting` one: it cannot move until the user is back, so list it under Needs you. A session that does not hold
   the shutdown will be stopped.
5. While `hold` is `true`, wait 10 minutes with the harness's wake-up mechanism and run `scripts/afk.sh agents` again.
   After 4 hours of waiting, run `scripts/afk.sh release`, leave the computer on, name the sessions that held it under
   Shutdown, and skip to the final message.
6. Write the sessions `agents` listed under Shutdown, then run `scripts/afk.sh shutdown`. It schedules the shutdown in
   2 minutes, so the session can end cleanly.
7. Write the result under Shutdown: the time it was scheduled and the `cancel` command it printed, or the `error`. When
   the shutdown fails or the call is denied, do not try another way: run `scripts/afk.sh release`, leave the computer
   on, and say why under Shutdown.
8. End with a final message of at most three lines: the report's path, the number of items in Needs you, and the
   shutdown's state. Do nothing after it.

## Done when

- **C1.** After the skill started, no question was put to the user and no step waited for an answer.
- **C2.** No outward-facing or irreversible action ran that the user had not authorized before going away, and no
  denied call was reached another way.
- **C3.** The report exists at the path step 1 named, with each of its five sections, and every parked item carries
  its options.
- **C4.** The shutdown was scheduled only after every item was finished or parked, nothing the session started was
  still running, `finish` printed `"last": true`, and the last `agents` run printed `"hold": false`.
- **C5.** A shutdown that failed or was denied left the computer on, and the report says why.
