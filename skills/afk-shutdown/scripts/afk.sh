#!/usr/bin/env bash
# Session markers, keep-awake, and a delayed shutdown for the afk skill.
#
#   afk.sh start                     register this session; keep the machine awake
#   afk.sh beat <id>                 mark the session still working
#   afk.sh finish <id>               unregister; report whether other afk sessions are still working
#   afk.sh release                   stop keeping the machine awake (when it stays on)
#   afk.sh agents                    list the other agent sessions running, and whether any holds the shutdown
#   afk.sh shutdown [--delay <min>] [--dry-run]
#                                    schedule the shutdown (default 2 minutes)
#
# Every command prints one JSON object on stdout.
# AFK_SHUTDOWN_CMD replaces the program that powers the machine off (shutdown, shutdown.exe, and
# the sudo before it), so a test can point it at a recorder; it gets the platform's arguments.
# AFK_DIR (default ~/.afk) holds the state. A marker untouched for AFK_STALE_MINUTES
# (default 180) belongs to a session that died, and no longer holds the shutdown.
set -euo pipefail

dir="${AFK_DIR:-$HOME/.afk}"
sessions="$dir/sessions"
stale_min="${AFK_STALE_MINUTES:-180}"
awake_pid="$dir/awake.pid"
mkdir -p "$sessions"

platform() {
	case "$(uname -s)" in
	Darwin) echo macos ;;
	MINGW* | MSYS* | CYGWIN*) echo windows ;;
	Linux) if grep -qi microsoft /proc/version 2>/dev/null; then echo wsl; else echo linux; fi ;;
	*) echo unknown ;;
	esac
}

json_str() { printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"; }

# JSON array of the live markers other than $1.
others_json() {
	local out="" f
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		f="$(basename "$f")"
		[ "$f" = "$1" ] && continue
		out="$out${out:+,}$(json_str "$f")"
	done < <(find "$sessions" -type f -mmin "-$stale_min" 2>/dev/null)
	printf '[%s]' "$out"
}

awake_running() { [ -f "$awake_pid" ] && kill -0 "$(cat "$awake_pid")" 2>/dev/null; }

start_awake() {
	if awake_running; then echo running; return; fi
	case "$(platform)" in
	wsl | windows)
		command -v powershell.exe >/dev/null || { echo unavailable; return; }
		nohup powershell.exe -NoProfile -NonInteractive -Command - >/dev/null 2>&1 <<'PS' &
$s = Add-Type -Name A -Namespace W -PassThru -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[void]$s::SetThreadExecutionState([uint32]"0x80000001")
Start-Sleep -Seconds 86400
PS
		;;
	macos) nohup caffeinate -i -t 86400 >/dev/null 2>&1 & ;;
	linux)
		command -v systemd-inhibit >/dev/null || { echo unavailable; return; }
		nohup systemd-inhibit --what=sleep:idle --who=afk --why="agent working while the user is away" sleep 86400 >/dev/null 2>&1 &
		;;
	*) echo unavailable; return ;;
	esac
	echo $! >"$awake_pid"
	echo started
}

stop_awake() {
	if awake_running; then kill "$(cat "$awake_pid")" 2>/dev/null || true; fi
	rm -f "$awake_pid"
}

AGENTS="claude codex cursor-agent copilot opencode gemini"
CLAUDE_SESSIONS="${CLAUDE_SESSIONS_DIR:-$HOME/.claude/sessions}"

# The pids of this script's ancestors: the agent session running it is one of them.
ancestors() {
	local p=$$
	while [ -n "$p" ] && [ "$p" -gt 1 ]; do
		echo "$p"
		p="$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')"
	done
}

# cyber-mux, the cyberuni multiplexer CLI: on PATH, at AFK_CYBER_MUX, or fetched with npx.
cyber_mux() {
	if [ -n "${AFK_CYBER_MUX:-}" ]; then timeout 60 $AFK_CYBER_MUX "$@"
	elif command -v cyber-mux >/dev/null; then timeout 60 cyber-mux "$@"
	else timeout 120 npx -y cyber-mux@0.14 "$@"; fi
}

# The multiplexer pane a process runs in, from its environment (Linux only).
pane_of() {
	[ -r "/proc/$1/environ" ] || return 0
	tr '\0' '\n' <"/proc/$1/environ" 2>/dev/null | sed -n 's/^HERDR_PANE_ID=//p; s/^TMUX_PANE=//p' | head -1
}

# cyberlegion, the cyberuni agent registry, at 2.4.0 or later (the first to report a unit's
# activity): at AFK_CYBERLEGION, on PATH, or fetched with npx.
legion=""
pick_legion() {
	local c v
	for c in "${AFK_CYBERLEGION:-}" cyberlegion; do
		[ -n "$c" ] && command -v "${c%% *}" >/dev/null || continue
		v="$(timeout 30 $c --version 2>/dev/null | tail -1)" || continue
		if [ -n "$v" ] && [ "$(printf '%s\n2.4.0\n' "$v" | sort -V | head -1)" = 2.4.0 ]; then
			legion="$c"
			return
		fi
	done
	legion="npx -y cyberlegion@^2.4"
}
legion_cli() { timeout 120 $legion "$@"; }

# JSON array of the other live cyberlegion units, of any harness, or a failure when
# cyberlegion cannot answer. A unit with an activity (working, idle, blocked, done) is live.
# An `unknown` one may be a record whose session ended, so `unit show` probes its liveness:
# `gone` and `none` (no session) drop it; when liveness is `unknown` too, it counts only if it
# was seen in the last AFK_STALE_MINUTES.
legion_units() {
	local who self self_pane="${HERDR_PANE_ID:-${TMUX_PANE:-}}" id l live=""
	pick_legion
	who="$(legion_cli who --format json 2>/dev/null)" || return 1
	jq -e 'type == "array" and all(.[]; has("activity"))' <<<"$who" >/dev/null 2>&1 || return 1
	self="$(legion_cli unit whoami --format json 2>/dev/null | jq -r '.id // ""' 2>/dev/null || true)"
	for id in $(jq -r '.[] | select(.status == "active" and .activity == "unknown") | .id' <<<"$who"); do
		[ "$id" = "$self" ] && continue
		l="$(legion_cli unit show "$id" --format json 2>/dev/null | jq -r '.liveness // "unknown"' 2>/dev/null || true)"
		live="$live${live:+,}$(json_str "$id"):$(json_str "${l:-unknown}")"
	done
	jq -c --arg self "$self" --arg selfpane "$self_pane" --argjson live "{$live}" --argjson stale "$stale_min" '
		def seen: (.lastSeen // "1970-01-01T00:00:00Z") | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601;
		(now - $stale * 60) as $cut
		| [.[] | select(.status == "active" and .id != $self and ($selfpane == "" or (.pane.id // "") != $selfpane))
			| (if .activity == "unknown" then ($live[.id] // "unknown") else "live" end) as $l
			| select($l == "live" or ($l == "unknown" and seen > $cut))
			| {unit: .handle, agent: (.harness // "unknown"), status: .activity, liveness: $l,
				pane: (.pane.id // null), cwd: (.cwd // "")}]' <<<"$who"
}

# Every other agent session, and whether it holds the shutdown.
# 1. cyberlegion lists its live units, whatever their harness, with each one's activity
#    (working, idle, blocked, done, unknown). When cyberlegion is missing or fails,
#    cyber-mux lists the agent in every multiplexer pane, with the same statuses.
# 2. A process scan finds the agents outside those panes. Claude Code writes its status
#    (busy, idle, waiting) to ~/.claude/sessions/<pid>.json; another agent reports none.
# A working, busy, or unknown session holds the shutdown. Idle and done ones do not, and
# neither do blocked or waiting ones, which cannot move until the user is back.
agents_json() {
	command -v jq >/dev/null || {
		printf '{"hold":true,"error":"jq is not installed","source":"none","sessions":[]}\n'
		return
	}
	local mine source=none known="[]" all_panes self="" panes="[]" procs="" name pid pane status cwd f
	mine=" $(ancestors | tr '\n' ' ') "
	if panes="$(legion_units)"; then
		source=cyberlegion
		known="$(jq -c '[.[].pane | select(. != null)]' <<<"$panes")"
	elif all_panes="$(cyber_mux list --format json 2>/dev/null | jq -ce '.panes')"; then
		source=cyber-mux
		self="$(cyber_mux doctor --format json 2>/dev/null | jq -r '.pane // ""' 2>/dev/null || true)"
		panes="$(jq -c --arg self "$self" '[.[] | select(.harness != null and .id != $self)
			| {pane: .id, agent: .harness, status: (.agentStatus // "unknown"), cwd: (.cwd // "")}]' <<<"$all_panes")"
		known="$(jq -c '[.[].id]' <<<"$all_panes")"
	else
		panes="[]"
	fi
	for name in $AGENTS; do
		for pid in $(pgrep -x "$name" 2>/dev/null); do
			case "$mine" in *" $pid "*) continue ;; esac
			pane="$(pane_of "$pid")"
			if [ -n "$pane" ] && jq -e --arg p "$pane" 'index($p) != null' <<<"$known" >/dev/null; then
				continue
			fi
			status=unknown cwd=""
			f="$CLAUDE_SESSIONS/$pid.json"
			if [ "$name" = claude ] && [ -f "$f" ]; then
				status="$(jq -r '.status // "unknown"' "$f" 2>/dev/null || echo unknown)"
				cwd="$(jq -r '.cwd // ""' "$f" 2>/dev/null || true)"
			fi
			procs="$procs${procs:+,}$(jq -cn --argjson pid "$pid" --arg a "$name" --arg s "$status" --arg c "$cwd" \
				'{pid: $pid, agent: $a, status: $s, cwd: $c}')"
		done
	done
	jq -cn --argjson panes "$panes" --argjson procs "[$procs]" --arg source "$source" '
		def holds: . == "working" or . == "busy" or . == "unknown";
		($panes + $procs) as $all
		| {hold: any($all[]; .status | holds), source: $source,
			sessions: [$all[] | . + {holds: (.status | holds)}]}'
}

cmd="${1:-}"
shift || true
case "$cmd" in
start)
	id="$(date +%Y%m%d-%H%M%S)-$$"
	printf 'cwd=%s\nstarted=%s\n' "$PWD" "$(date -Iseconds)" >"$sessions/$id"
	awake="$(start_awake)"
	printf '{"id":%s,"platform":%s,"awake":%s,"others":%s}\n' \
		"$(json_str "$id")" "$(json_str "$(platform)")" "$(json_str "$awake")" "$(others_json "$id")"
	;;
beat)
	id="${1:?usage: afk.sh beat <id>}"
	[ -f "$sessions/$id" ] || printf 'cwd=%s\n' "$PWD" >"$sessions/$id"
	touch "$sessions/$id"
	printf '{"id":%s,"ok":true}\n' "$(json_str "$id")"
	;;
finish)
	id="${1:?usage: afk.sh finish <id>}"
	rm -f "$sessions/$id"
	others="$(others_json "$id")"
	last=false
	[ "$others" = "[]" ] && last=true
	printf '{"id":%s,"last":%s,"others":%s}\n' "$(json_str "$id")" "$last" "$others"
	;;
agents)
	agents_json
	;;
release)
	stop_awake
	printf '{"awake":"stopped"}\n'
	;;
shutdown)
	delay=2 dry=false
	while [ $# -gt 0 ]; do
		case "$1" in
		--delay) delay="${2:?--delay needs minutes}"; shift 2 ;;
		--dry-run) dry=true; shift ;;
		*) echo "unknown option: $1" >&2; exit 2 ;;
		esac
	done
	p="$(platform)"
	over="${AFK_SHUTDOWN_CMD:-}"
	case "$p" in
	wsl | windows)
		# WSL puts the Windows PATH on its own by default, and Git Bash keeps it.
		exe="${over:-$(command -v shutdown.exe || true)}"
		if [ -z "$exe" ]; then
			printf '{"platform":%s,"scheduled":false,"error":%s}\n' "$(json_str "$p")" \
				"$(json_str "shutdown.exe is not on PATH; on WSL, check that appendWindowsPath is not false in /etc/wsl.conf")"
			exit 1
		fi
		run=(env MSYS_NO_PATHCONV=1 "$exe" /s /t "$((delay * 60))")
		cancel="shutdown.exe /a"
		;;
	macos)
		if [ -n "$over" ]; then run=("$over" -h "+$delay"); else run=(sudo -n shutdown -h "+$delay"); fi
		cancel="sudo killall shutdown"
		;;
	linux)
		if [ -n "$over" ]; then run=("$over" -h "+$delay")
		elif [ "$(id -u)" = 0 ]; then run=(shutdown -h "+$delay")
		else run=(sudo -n shutdown -h "+$delay"); fi
		cancel="sudo shutdown -c"
		;;
	*)
		printf '{"platform":%s,"scheduled":false,"error":"unsupported platform"}\n' "$(json_str "$p")"
		exit 1
		;;
	esac
	command_text="${run[*]}"
	if [ "$dry" = true ]; then
		printf '{"platform":%s,"command":%s,"cancel":%s,"scheduled":false,"dryRun":true}\n' \
			"$(json_str "$p")" "$(json_str "$command_text")" "$(json_str "$cancel")"
		exit 0
	fi
	if err="$("${run[@]}" 2>&1)"; then
		printf '{"platform":%s,"command":%s,"cancel":%s,"scheduled":true,"delayMinutes":%s}\n' \
			"$(json_str "$p")" "$(json_str "$command_text")" "$(json_str "$cancel")" "$delay"
	else
		printf '{"platform":%s,"command":%s,"scheduled":false,"error":%s}\n' \
			"$(json_str "$p")" "$(json_str "$command_text")" "$(json_str "$err")"
		exit 1
	fi
	;;
*)
	echo "usage: afk.sh start | beat <id> | finish <id> | agents | release | shutdown [--delay <min>] [--dry-run]" >&2
	exit 2
	;;
esac
