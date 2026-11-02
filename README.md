# AgentPulse

AgentPulse is a native macOS menu bar utility for monitoring local Codex and Claude Code activity.

## What it does

- Detects Codex and Claude Code processes and groups helper processes under their agent process.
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

## Project layout

- `Sources/AgentPulse/Detectors/` detects supported local agent processes.
- `Sources/AgentPulse/Core/` manages process sessions and their lifecycle.
- `Sources/AgentPulse/Services/` discovers Codex logs and extracts token-count metadata.
- `Sources/AgentPulse/Storage/` persists session and usage records.
- `Sources/AgentPulse/UI/` contains the menu bar panel and dashboard.
- `Tests/AgentPulseTests/` covers detection, session persistence, and usage parsing.
