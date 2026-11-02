import Foundation
import Testing

@testable import AgentPulse

private func process(
    _ pid: Int32,
    parent: Int32,
    executable: String,
    command: String = "",
    startedAt: String = "Mon Nov 1 10:00:00 2026"
) -> AgentProcess {
    AgentProcess(
        pid: pid,
        parentPID: parent,
        startedAt: startedAt,
        executable: executable,
        commandLine: command
    )
}

@Test func detectsOnlyEntryPointsAndCollapsesAgentChildren() {
    let detector = AgentDetector()
    let results = detector.detectAgents(in: [
        process(100, parent: 1, executable: "/opt/homebrew/bin/codex"),
        process(101, parent: 100, executable: "/opt/homebrew/bin/codex"),
        process(102, parent: 100, executable: "/usr/bin/node", command: "node helper.js"),
        process(200, parent: 1, executable: "/usr/local/bin/claude"),
        process(
            300, parent: 1, executable: "/usr/bin/node", command: "node -e 'echo codex claude'"),
    ])

    #expect(results.map(\.process.pid) == [100, 200])
    #expect(results.map(\.agentType) == [.codex, .claude])
}

@Test func recognizesExplicitNodeCliEntryPath() {
    let detector = AgentDetector()
    let results = detector.detectAgents(in: [
        process(
            400, parent: 1, executable: "/usr/local/bin/node",
            command: "node /usr/local/lib/node_modules/@anthropic-ai/claude-code/cli.js")
    ])

    #expect(results.count == 1)
    #expect(results.first?.agentType == .claude)
}

@Test func processStartTimeDistinguishesReusedPID() {
    let first = process(
        500, parent: 1, executable: "/opt/homebrew/bin/codex", startedAt: "Mon Nov 1 10:00:00 2026")
    let replacement = process(
        500, parent: 1, executable: "/opt/homebrew/bin/codex", startedAt: "Mon Nov 1 10:01:00 2026")
    let firstIdentity = DetectedAgentProcess(agentType: .codex, process: first).id
    let replacementIdentity = DetectedAgentProcess(agentType: .codex, process: replacement).id

    #expect(firstIdentity != replacementIdentity)
}

@Test func parsesValidProcessLine() {
    let inspector = ProcessInspector()
    let parsed = inspector.parseProcessLine(
        "  123  1 Mon Nov 1 10:00:00 2026 /usr/bin/codex /usr/bin/codex"
    )

    #expect(parsed?.pid == 123)
    #expect(parsed?.parentPID == 1)
    #expect(parsed?.startedAt == "Mon Nov 1 10:00:00 2026")
    #expect(parsed?.executable == "/usr/bin/codex")
    #expect(parsed?.commandLine == "/usr/bin/codex")
}

@Test func rejectsMalformedProcessLines() {
    let inspector = ProcessInspector()

    #expect(inspector.parseProcessLine("") == nil)
    #expect(inspector.parseProcessLine("not-a-pid 1 Mon Nov 1 10:00:00 2026 /usr/bin/codex") == nil)
    #expect(inspector.parseProcessLine("123 1 Mon Nov 1 10:00:00 2026") == nil)
}

@Test func preservesSpacesInCommandLine() {
    let inspector = ProcessInspector()
    let parsed = inspector.parseProcessLine(
        "  456  1 Mon Nov 1 10:00:00 2026 /usr/bin/node node /path/to/agent.js --label \"my agent\""
    )

    #expect(parsed?.executable == "/usr/bin/node")
    #expect(parsed?.commandLine == "node /path/to/agent.js --label \"my agent\"")
}
@Test func agentSessionCanBeEncodedAndDecoded() throws {

    let identity = ProcessIdentity(
        pid: 123,
        startedAt: "Mon Nov 1 10:00:00 2026",
        executable: "/usr/bin/codex",
        commandLine: "/usr/bin/codex"
    )

    let original = AgentSession(
        processIdentity: identity,
        agentType: .codex,
        startedAt: Date(timeIntervalSince1970: 1_800_000_000)
    )

    let encoder = JSONEncoder()
    let decoder = JSONDecoder()

    let data = try encoder.encode(original)

    let restored = try decoder.decode(
        AgentSession.self,
        from: data
    )

    #expect(restored.id == original.id)
    #expect(restored.agentType == original.agentType)
    #expect(restored.processIdentity == original.processIdentity)
    #expect(restored.startedAt == original.startedAt)
    #expect(restored.endedAt == nil)
}
