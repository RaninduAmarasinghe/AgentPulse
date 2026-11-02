# AgentPulse

AgentPulse is a native macOS menu bar utility for monitoring local Codex and Claude Code activity.

## What it does

- Detects Codex and Claude Code processes and groups helper processes under their agent process.
- Counts one logical session per same-agent process tree, keeps separately launched roots separate, and ignores persistent Codex `app-server` hosts.
- Records session starts, last observations, and end times locally.
- Shows a live menu bar panel and a dashboard with current activity and session history.
- Reads token-count metadata from local Codex rollout JSONL files. It does not display prompts or conversation contents.
- Reads process arguments only in memory when needed to recognize JavaScript agent entry points; arguments are not saved in session history.
- Keeps Claude Code activity time separate from Codex token data. Cost estimates are not shown without verified model and pricing information.

## Run

Requires macOS 13 or later and the Swift toolchain selected by Xcode Command Line Tools.

```sh
swift run AgentPulse
```

To create a launchable menu bar app bundle:

```sh
./Scripts/package-app.sh
open .build/AgentPulse.app
```

If Command Line Tools selects an SDK built by a different Swift version, point the packaging script at an installed SDK explicitly:

```sh
MACOS_SDK_PATH=/Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk ./Scripts/package-app.sh
```

AgentPulse stores session history in `~/Library/Application Support/AgentPulse/sessions.json`. It reads Codex rollout files from `~/.codex/sessions/` when that directory is available.

## Session identity and time

Codex rollout metadata includes a session UUID, but does not expose a reliable mapping from that UUID to an operating-system PID. AgentPulse therefore uses the root process plus observed same-agent descendants as its fallback identity. Persisted process identities include PID, process start time, and executable; child identities remain attached to the logical session so the session can survive a root/child exit. `identityConfidence` records whether a session has observed process-tree evidence or relies on a single process anchor. Persistent `codex app-server` services are excluded because they host clients rather than represent one user's session.

Time Today adds the portion of each logical session that overlaps the current local calendar day. Concurrent independent sessions count additively. Child processes do not add time because they remain members of one session. If AgentPulse is closed while an agent process continues, the session resumes only when the same process identity or a previously observed member is found on the first successful scan; otherwise it ends at the last observation.

Codex sessions hosted entirely inside a persistent editor or desktop `app-server` cannot be mapped to individual OS process trees with available metadata. Those sessions are intentionally not inferred from rollout-file modification times, which cannot distinguish active work from an idle session.

## Project layout

- `Sources/AgentPulse/Detectors/` detects supported local agent processes.
- `Sources/AgentPulse/Core/` manages process sessions and their lifecycle.
- `Sources/AgentPulse/Services/` discovers Codex logs and extracts token-count metadata.
- `Sources/AgentPulse/Storage/` persists session and usage records.
- `Sources/AgentPulse/UI/` contains the menu bar panel and dashboard.
- `Tests/AgentPulseTests/` covers detection, session persistence, and usage parsing.
