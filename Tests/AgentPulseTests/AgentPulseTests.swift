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
        process(300, parent: 1, executable: "/usr/bin/node", command: "node -e 'echo codex claude'"),
    ])

    #expect(results.map(\.process.pid) == [100, 200])
    #expect(results.map(\.agentType) == [.codex, .claude])
}

@Test func recognizesExplicitNodeCliEntryPath() {
    let detector = AgentDetector()
    let results = detector.detectAgents(in: [
        process(400, parent: 1, executable: "/usr/local/bin/node", command: "node /usr/local/lib/node_modules/@anthropic-ai/claude-code/cli.js"),
    ])

    #expect(results.count == 1)
    #expect(results.first?.agentType == .claude)
}

@Test func processStartTimeDistinguishesReusedPID() {
    let first = process(500, parent: 1, executable: "/opt/homebrew/bin/codex", startedAt: "Mon Nov 1 10:00:00 2026")
    let replacement = process(500, parent: 1, executable: "/opt/homebrew/bin/codex", startedAt: "Mon Nov 1 10:01:00 2026")
    let firstIdentity = DetectedAgentProcess(agentType: .codex, process: first).id
    let replacementIdentity = DetectedAgentProcess(agentType: .codex, process: replacement).id

    #expect(firstIdentity != replacementIdentity)
}
