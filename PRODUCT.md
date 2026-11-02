# Product

<!-- impeccable:product-schema 1 -->

## Platform

macOS (native Swift application; confirmed by the existing Swift package and process-monitoring code)

## Users

Assumption based on the repository: developers who run local Codex or Claude Code sessions and want to see when agents are active and how much time they use.

## Product Purpose

AgentPulse monitors supported local AI agent processes, records session start and end times, and helps the user understand agent activity over time. Success means a developer can glance at the app to see what is active and review prior sessions without sending local activity data elsewhere.

## Positioning

AgentPulse observes local process activity and Codex's local token-count metadata. It does not infer activity from cloud accounts or transmit prompts and conversations.

## Operating Context

Assumption: the app runs alongside coding tools on the user's Mac, with a menu bar presence for quick checks and a window for session history and usage details.

## Capabilities and Constraints

- Existing code detects Codex and Claude Code processes and collapses helper descendants into their entry process.
- Session lifecycle data is stored locally in Application Support.
- Codex token-count JSONL parsing, local session-file discovery, and durable per-session usage tracking are in progress.
- Claude process activity and elapsed time are supported; Claude token usage is undecided and must not be shown as available until a local source is implemented.
- Cost estimates require trustworthy model-specific pricing data. No rates or cost claims are established in the repository.
- Local process names and Codex usage metadata may be read; prompt and message contents must not be retained or displayed.
- Process arguments are inspected transiently only when needed to recognize a JavaScript agent entry point; they are excluded from persisted session identity.
- This record assumes a menu bar utility with a dashboard window; confirm or revise when product direction is available.

## Evidence on Hand

The Swift package and source files in `Sources/AgentPulse/` are the only product evidence. No product logo, published pricing source, or customer evidence is present.

## Product Principles

- Keep monitored data on the Mac.
- Make active work and session duration understandable at a glance.
- Distinguish observed facts from estimates.
- Never imply token or cost coverage for an agent when the source is unavailable.
