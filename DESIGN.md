# AgentPulse Interface

## Direction

The macOS interface treats local agent activity as a flight recorder: current processes appear as live signals, completed work becomes a session log, and token readings are labeled by their actual source. The direction is an implementation assumption from the repository and the unreturned direction round; revise it if the product owner chooses another path.

## Visual system

- **Color:** near-black graphite surfaces, hairline slate dividers, amber for measured usage and scan actions, and green for active signals. Secondary text uses cool gray with a clear foreground/background separation.
- **Composition:** a fixed navigation rail opens into a wide recorder surface. Metrics sit in one ruled band; live and recent sessions read as rows separated by single-pixel lines. No nested card grid.
- **Typography:** rounded system sans for titles and labels, system monospaced for process IDs, time, scan states, and token counts. Numerals use tabular spacing where practical.
- **Controls:** native SwiftUI buttons and SF Symbols, with plain labels and explicit action names. The menu bar popover presents active agents and two summary readings, then opens the full recorder window.
- **State:** active sessions are green, tracked token totals are amber, unavailable data is described in words, and no rate-based cost is shown without verified model and pricing data.
- **Motion:** numeric metric changes use a short numeric text transition. Data remains visible without animation or hover.

## Surfaces

- **Menu bar panel:** 320 points wide, glanceable active agents, session durations, today time, Codex token total, a dashboard action, and a quit action.
- **Dashboard window:** minimum 820 × 580 points; Overview, Session log, and Usage recorder sections. The window uses native scrolling and supports resizing beyond the minimum.

## Content and privacy

Only local activity and token-count metadata are displayed. Prompt/message payloads are skipped by the typed JSONL decoder. Process arguments may be inspected transiently to identify JavaScript agent entry points, but persisted process identities omit them. Claude Code token usage and dollar cost remain explicitly unavailable until their sources are reliable.
