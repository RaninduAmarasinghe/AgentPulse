import Foundation
import Testing

@testable import AgentPulse

private final class MemorySessionRepository: SessionRepository {
    var sessions: [AgentSession]
    var saveCount = 0

    init(sessions: [AgentSession] = []) {
        self.sessions = sessions
    }

    func loadSessions() throws -> [AgentSession] { sessions }

    func saveSessions(_ sessions: [AgentSession]) throws {
        self.sessions = sessions
        saveCount += 1
    }
}

private enum TestUsageRepositoryError: Error {
    case saveFailed
}

private final class InMemoryUsageRepository: UsageRepository {
    var records: [TokenUsageRecord]
    var shouldFailSave: Bool

    init(records: [TokenUsageRecord] = [], shouldFailSave: Bool = false) {
        self.records = records
        self.shouldFailSave = shouldFailSave
    }

    func loadRecords() throws -> [TokenUsageRecord] { records }

    func saveRecords(_ records: [TokenUsageRecord]) throws {
        if shouldFailSave { throw TestUsageRepositoryError.saveFailed }
        self.records = records
    }
}

private func tokenUsage(
    input: Int,
    cached: Int,
    output: Int,
    reasoning: Int,
    total: Int
) -> TokenUsage {
    TokenUsage(
        inputTokens: input,
        cachedInputTokens: cached,
        outputTokens: output,
        reasoningOutputTokens: reasoning,
        totalTokens: total
    )
}

private func process(
    _ pid: Int32,
    parent: Int32,
    executable: String,
    command: String = "",
    startedAt: String = "Mon Nov 1 10:00:00 2026",
    terminal: String? = nil
) -> AgentProcess {
    AgentProcess(
        pid: pid,
        parentPID: parent,
        startedAt: startedAt,
        executable: executable,
        commandLine: command,
        terminal: terminal
    )
}

private func temporaryJSONL(_ contents: String, extension fileExtension: String = "jsonl") throws
    -> URL
{
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("AgentPulseTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent("fixture.\(fileExtension)")
    try contents.write(to: url, atomically: true, encoding: .utf8)
    return url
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

@Test func detectsSameTypeProcessTreeAsOneInstanceAndKeepsSeparateLaunches() {
    let root = process(100, parent: 1, executable: "/usr/local/bin/codex")
    let child = process(101, parent: 100, executable: "/usr/local/bin/codex")
    let grandchild = process(102, parent: 101, executable: "/usr/local/bin/codex")
    let second = process(200, parent: 1, executable: "/usr/local/bin/codex")
    let third = process(300, parent: 1, executable: "/usr/local/bin/codex")

    let results = AgentDetector().detectAgents(in: [root, child, grandchild, second, third])

    #expect(results.map(\.process.pid) == [100, 200, 300])
    #expect(results[0].relatedProcessIdentities.map(\.pid) == [100, 101, 102])
}

@Test func ignoresPersistentCodexAppServerProcesses() {
    let results = AgentDetector().detectAgents(in: [
        process(
            110, parent: 1, executable: "/opt/homebrew/li",
            command: "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex app-server --listen unix://"
        ),
        process(
            111, parent: 1, executable: "/opt/homebrew/li",
            command: "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex app-server daemon pid-update-loop"
        ),
    ])

    #expect(results.isEmpty)
}

@Test func detectsThreeIndependentClaudeSessionsAndMixedAgents() {
    let results = AgentDetector().detectAgents(in: [
        process(201, parent: 1, executable: "/usr/local/bin/claude"),
        process(202, parent: 1, executable: "/usr/local/bin/claude"),
        process(203, parent: 1, executable: "/usr/local/bin/claude"),
        process(204, parent: 1, executable: "/usr/local/bin/codex"),
    ])

    #expect(results.count == 4)
    #expect(results.filter { $0.agentType == .claude }.count == 3)
    #expect(results.filter { $0.agentType == .codex }.count == 1)
}

@Test func truncatedExecutableDoesNotUseCommandLineAsIdentity() {
    let results = AgentDetector().detectAgents(in: [
        process(
            400, parent: 1, executable: "/opt/homebrew/li",
            command: "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex",
            terminal: "ttys015"
        )
    ])

    #expect(results.isEmpty)
}

@Test func detectsFullPathCodexCLIAndExcludesChatGPTHelpers() {
    let results = AgentDetector().detectAgents(in: [
        process(410, parent: 1, executable: "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex"),
        process(411, parent: 1, executable: "/Applications/ChatGPT.app/Contents/Frameworks/Codex Framework.framework/Helpers/Codex (Service).app/Contents/MacOS/Codex (Service)"),
        process(412, parent: 1, executable: "/Applications/ChatGPT.app/Contents/Frameworks/Codex Framework.framework/Helpers/Codex (Renderer).app/Contents/MacOS/Codex (Renderer)"),
        process(413, parent: 1, executable: "/Applications/ChatGPT.app/Contents/Frameworks/Codex Framework.framework/Helpers/browser_crashpad_handler"),
        process(414, parent: 1, executable: "/Users/test/.codex/computer-use/Codex Computer Use.app/Contents/MacOS/SkyComputerUseService"),
    ])

    #expect(results.map(\.process.pid) == [410])
    #expect(results.first?.agentType == .codex)
}

@Test func processInspectorUsesResolvedExecutablePathWithSpaces() throws {
    let line = "  415  1 Mon Nov 1 10:00:00 2026 ?? /Applications/Ch /Applications/ChatGPT.app/Contents/Frameworks/Codex Framework.framework/Helpers/Codex (Renderer)"
    let parsed = try #require(ProcessInspector().parseProcessLine(line))
    let withResolvedPath = AgentProcess(pid: parsed.pid, parentPID: parsed.parentPID, startedAt: parsed.startedAt,
        executable: "/Applications/ChatGPT.app/Contents/Frameworks/Codex Framework.framework/Helpers/Codex (Renderer)",
        commandLine: parsed.commandLine, terminal: parsed.terminal)

    #expect(AgentDetector().detectAgents(in: [withResolvedPath]).isEmpty)
}

@Test func falsePositiveSessionsReconcileWithoutEndingRealCodex() throws {
    let helper = DetectedAgentProcess(agentType: .codex, process: process(420, parent: 1, executable: "/Applications/Ch"))
    let cli = DetectedAgentProcess(agentType: .codex, process: process(421, parent: 1, executable: "/opt/homebrew/bin/codex"))
    let repository = MemorySessionRepository()
    let manager = try SessionManager(repository: repository)
    let detector = AgentDetector()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    _ = try manager.synchronize(with: [helper, cli], at: now)
    let cliID = try #require(manager.currentSessions.first(where: { $0.processIdentity.pid == 421 })?.id)

    let afterFix = detector.detectAgents(in: [
        process(420, parent: 88371, executable: "/Applications/ChatGPT.app/Contents/Frameworks/Codex Framework.framework/Helpers/Codex (Renderer).app/Contents/MacOS/Codex (Renderer)"),
        process(421, parent: 1, executable: "/opt/homebrew/bin/codex"),
    ])
    _ = try manager.synchronize(with: afterFix, at: now.addingTimeInterval(2))

    #expect(manager.currentSessions.count == 1)
    #expect(manager.currentSessions[0].id == cliID)
    #expect(manager.completedSessions.count == 1)
    #expect(manager.completedSessions[0].processIdentity.pid == 420)
    #expect(repository.sessions.count == 2)
}

@Test func unrelatedNodeArgumentsDoNotCreateCodexSessions() {
    let results = AgentDetector().detectAgents(in: [
        process(
            401, parent: 1, executable: "/usr/local/bin/node",
            command: "node app.js --description /codex/helper.js"
        )
    ])

    #expect(results.isEmpty)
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
        "  123  1 Mon Nov 1 10:00:00 2026 ttys001 /usr/bin/codex /usr/bin/codex"
    )

    #expect(parsed?.pid == 123)
    #expect(parsed?.parentPID == 1)
    #expect(parsed?.startedAt == "Mon Nov 1 10:00:00 2026")
    #expect(parsed?.executable == "/usr/bin/codex")
    #expect(parsed?.commandLine == "/usr/bin/codex")
    #expect(parsed?.terminal == "ttys001")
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
        "  456  1 Mon Nov 1 10:00:00 2026 ttys002 /usr/bin/node node /path/to/agent.js --label \"my agent\""
    )

    #expect(parsed?.executable == "/usr/bin/node")
    #expect(parsed?.commandLine == "node /path/to/agent.js --label \"my agent\"")
    #expect(parsed?.terminal == "ttys002")
}

@Test func parsesProcessStartTimeIntoDate() throws {
    let parsed = try #require(
        process(457, parent: 1, executable: "/usr/bin/codex",
                startedAt: "Sun Nov 1 10:00:00 2026").startedAtDate
    )
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "MMM d HH:mm:ss yyyy"
    let expected = try #require(formatter.date(from: "Nov 1 10:00:00 2026"))

    #expect(parsed == expected)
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

@Test func sessionDisplayModelUsesAgentLanguageAndTimestampDuration() {
    let startedAt = Date(timeIntervalSince1970: 1_800_000_000)
    let session = AgentSession(
        processIdentity: ProcessIdentity(
            pid: 88_413, startedAt: "Sun Nov 1 10:00:00 2026", executable: "/private/codex"),
        agentType: .codex,
        startedAt: startedAt
    )

    let display = AgentSessionDisplayModel(session: session, asOf: startedAt.addingTimeInterval(905))

    #expect(display.agentName == "Codex")
    #expect(display.statusLabel == "Active session")
    #expect(display.durationLabel == "15:05")
}

@Test func agentSessionDecodesLegacyPersistenceWithoutLogicalIdentityFields() throws {
    let original = AgentSession(
        processIdentity: ProcessIdentity(
            pid: 124, startedAt: "Sun Nov 1 10:00:00 2026", executable: "/usr/bin/codex"),
        agentType: .codex,
        startedAt: Date(timeIntervalSince1970: 1_800_000_000)
    )
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let encoded = try encoder.encode(original)
    var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    object.removeValue(forKey: "relatedProcessIdentities")
    object.removeValue(forKey: "identityConfidence")
    let legacyData = try JSONSerialization.data(withJSONObject: object)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601

    let restored = try decoder.decode(AgentSession.self, from: legacyData)

    #expect(restored.id == original.id)
    #expect(restored.relatedProcessIdentities == [original.processIdentity])
    #expect(restored.identityConfidence == .processAnchor)
}


@Test func sessionManagerRestoresActiveSessionsAtLastObservation() throws {
    let identity = ProcessIdentity(
        pid: 123,
        startedAt: "Mon Nov 1 10:00:00 2026",
        executable: "/usr/bin/codex",
        commandLine: "/usr/bin/codex"
    )
    let startedAt = Date(timeIntervalSince1970: 1_800_000_000)
    let lastObservedAt = startedAt.addingTimeInterval(120)
    let repository = MemorySessionRepository(sessions: [
        AgentSession(
            processIdentity: identity,
            agentType: .codex,
            startedAt: startedAt,
            lastObservedAt: lastObservedAt
        )
    ])

    let manager = try SessionManager(repository: repository)

    #expect(manager.currentSessions.isEmpty)
    #expect(manager.completedSessions.count == 1)
    #expect(manager.completedSessions[0].endedAt == lastObservedAt)
    #expect(manager.completedSessions[0].duration == 120)
}

@Test func sessionManagerPersistsStartsObservationsAndEnds() throws {
    let repository = MemorySessionRepository()
    let manager = try SessionManager(repository: repository)
    let firstScan = Date(timeIntervalSince1970: 1_800_000_000)
    let secondScan = firstScan.addingTimeInterval(2)
    let process = DetectedAgentProcess(
        agentType: .codex,
        process: process(123, parent: 1, executable: "/usr/bin/codex")
    )

    let startEvents = try manager.synchronize(with: [process], at: firstScan)
    #expect(startEvents.count == 1)
    #expect(repository.sessions.count == 1)
    #expect(repository.sessions[0].isActive)
    #expect(repository.sessions[0].lastObservedAt == firstScan)

    let repeatedScanEvents = try manager.synchronize(with: [process], at: secondScan)
    #expect(repeatedScanEvents.isEmpty)
    #expect(repository.sessions[0].lastObservedAt == secondScan)
    #expect(repository.saveCount == 2)

    let endEvents = try manager.synchronize(with: [], at: secondScan.addingTimeInterval(2))
    #expect(endEvents.count == 1)
    #expect(repository.sessions[0].endedAt == secondScan.addingTimeInterval(2))
    #expect(repository.saveCount == 3)
}

@Test func sessionManagerCarriesLogicalIdentityAcrossRootAndChildExit() throws {
    let repository = MemorySessionRepository()
    let manager = try SessionManager(repository: repository)
    let root = process(600, parent: 1, executable: "/usr/bin/codex")
    let child = process(601, parent: 600, executable: "/usr/bin/codex")
    let detector = AgentDetector()
    let firstScan = detector.detectAgents(in: [root, child])
    let initialEvents = try manager.synchronize(
        with: firstScan, at: Date(timeIntervalSince1970: 1_800_000_000))
    let sessionID = try #require(manager.currentSessions.first?.id)

    // The child ends; the same logical session remains represented by its root.
    let childEnded = detector.detectAgents(in: [root])
    let childEndEvents = try manager.synchronize(
        with: childEnded, at: Date(timeIntervalSince1970: 1_800_000_002))
    #expect(initialEvents.count == 1)
    #expect(childEndEvents.isEmpty)
    #expect(manager.currentSessions.first?.id == sessionID)

    // If the root ends first, the already-observed child keeps the same session.
    let rootEnded = detector.detectAgents(in: [process(601, parent: 1, executable: "/usr/bin/codex")])
    let rootEndEvents = try manager.synchronize(
        with: rootEnded, at: Date(timeIntervalSince1970: 1_800_000_004))
    #expect(rootEndEvents.isEmpty)
    #expect(manager.currentSessions.first?.id == sessionID)

    let ended = try manager.synchronize(
        with: [], at: Date(timeIntervalSince1970: 1_800_000_006))
    let repeatedEmptyScan = try manager.synchronize(
        with: [], at: Date(timeIntervalSince1970: 1_800_000_008))
    #expect(ended.count == 1)
    #expect(repeatedEmptyScan.isEmpty)
    #expect(manager.completedSessions.first?.id == sessionID)
}

@Test func sessionManagerResumesPersistedLogicalSessionAfterRestart() throws {
    let identity = ProcessIdentity(
        pid: 700, startedAt: "Mon Nov 1 10:00:00 2026", executable: "/usr/bin/codex")
    let sessionID = UUID()
    let startedAt = Date(timeIntervalSince1970: 1_800_000_000)
    let observedAt = startedAt.addingTimeInterval(30)
    let repository = MemorySessionRepository(sessions: [
        AgentSession(
            id: sessionID, processIdentity: identity, agentType: .codex,
            startedAt: startedAt, lastObservedAt: observedAt)
    ])
    let manager = try SessionManager(repository: repository)
    let detected = DetectedAgentProcess(
        agentType: .codex,
        process: process(700, parent: 1, executable: "/usr/bin/codex",
                         startedAt: "Mon Nov 1 10:00:00 2026")
    )

    let events = try manager.synchronize(
        with: [detected], at: Date(timeIntervalSince1970: 1_800_000_100))

    #expect(events.isEmpty)
    #expect(manager.currentSessions.count == 1)
    #expect(manager.currentSessions[0].id == sessionID)
    #expect(manager.currentSessions[0].startedAt == startedAt)
}

@Test func restartMergesLegacyActiveProcessRecordsIntoOneLogicalSession() throws {
    let root = process(710, parent: 1, executable: "/usr/bin/codex", startedAt: "root start")
    let child = process(711, parent: 710, executable: "/usr/bin/codex", startedAt: "child start")
    let rootIdentity = DetectedAgentProcess(agentType: .codex, process: root).id
    let childIdentity = DetectedAgentProcess(agentType: .codex, process: child).id
    let firstStart = Date(timeIntervalSince1970: 1_800_000_000)
    let lastObserved = firstStart.addingTimeInterval(20)
    let primaryID = UUID()
    let repository = MemorySessionRepository(sessions: [
        AgentSession(
            id: primaryID, processIdentity: rootIdentity, agentType: .codex,
            startedAt: firstStart, lastObservedAt: lastObserved),
        AgentSession(
            processIdentity: childIdentity, agentType: .codex,
            startedAt: firstStart.addingTimeInterval(2), lastObservedAt: lastObserved),
    ])
    let manager = try SessionManager(repository: repository)

    _ = try manager.synchronize(
        with: AgentDetector().detectAgents(in: [root, child]),
        at: firstStart.addingTimeInterval(30)
    )

    #expect(manager.currentSessions.count == 1)
    #expect(manager.currentSessions[0].id == primaryID)
    #expect(manager.currentSessions[0].relatedProcessIdentities.count == 2)
    #expect(manager.completedSessions.isEmpty)
}

@Test func sessionManagerDoesNotReconnectReusedPID() throws {
    let repository = MemorySessionRepository()
    let manager = try SessionManager(repository: repository)
    let first = DetectedAgentProcess(
        agentType: .codex,
        process: process(800, parent: 1, executable: "/usr/bin/codex", startedAt: "old start")
    )
    _ = try manager.synchronize(with: [first], at: Date(timeIntervalSince1970: 1_800_000_000))
    let oldID = try #require(manager.currentSessions.first?.id)
    _ = try manager.synchronize(with: [], at: Date(timeIntervalSince1970: 1_800_000_010))

    let replacement = DetectedAgentProcess(
        agentType: .codex,
        process: process(800, parent: 1, executable: "/usr/bin/codex", startedAt: "new start")
    )
    let events = try manager.synchronize(
        with: [replacement], at: Date(timeIntervalSince1970: 1_800_000_020))

    #expect(events.count == 1)
    #expect(manager.currentSessions.first?.id != oldID)
}

@Test func timeTrackerClampsSessionsToLocalDayAndAddsConcurrentSessions() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    let todayStart = Date(timeIntervalSince1970: 1_800_000_000)
    let dayStart = calendar.startOfDay(for: todayStart)
    let startPreviousDay = dayStart.addingTimeInterval(-3_600)
    let firstEnd = dayStart.addingTimeInterval(7_200)
    let secondStart = dayStart.addingTimeInterval(3_600)
    let secondEnd = dayStart.addingTimeInterval(14_400)
    let sessions = [
        AgentSession(
            processIdentity: ProcessIdentity(pid: 901, startedAt: "a", executable: "/codex"),
            agentType: .codex, startedAt: startPreviousDay, endedAt: firstEnd),
        AgentSession(
            processIdentity: ProcessIdentity(pid: 902, startedAt: "b", executable: "/claude"),
            agentType: .claude, startedAt: secondStart, endedAt: secondEnd),
    ]

    let total = TimeTracker.duration(
        of: sessions, on: dayStart.addingTimeInterval(18_000), calendar: calendar)

    // 2 hours from the overnight session plus 3 concurrent hours.
    #expect(total == 18_000)
}


@Test func codexUsageParserReadsTokenCountMetadataFromPlainJSONL() throws {
    let fixture =
        #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":120,"cached_input_tokens":40,"output_tokens":18,"reasoning_output_tokens":6,"total_tokens":138},"last_token_usage":{"input_tokens":20,"cached_input_tokens":5,"output_tokens":8,"reasoning_output_tokens":2,"total_tokens":28}}}}"#
    let url = try temporaryJSONL(fixture)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let usage = try CodexUsageParser().parse(fileAt: url)

    #expect(
        usage
            == TokenUsage(
                inputTokens: 120,
                cachedInputTokens: 40,
                outputTokens: 18,
                reasoningOutputTokens: 6,
                totalTokens: 138
            ))
}

@Test func codexSessionFileDiscoveryFindsOnlyPlainRolloutJSONLRecursively() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("CodexSessions-\(UUID().uuidString)", isDirectory: true)
    let nested = root.appendingPathComponent("2026/11/02", isDirectory: true)
    try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let expected = nested.appendingPathComponent("rollout-example.jsonl")
    let compressed = nested.appendingPathComponent("rollout-compressed.jsonl.zst")
    let unrelated = nested.appendingPathComponent("other-rollout.jsonl")
    for url in [expected, compressed, unrelated] {
        try Data().write(to: url)
    }

    let discovered = try CodexSessionFileDiscovery(sessionsDirectoryURL: root).discover()

    #expect(discovered == [expected])
}

@Test func codexSessionFileDiscoveryReturnsEmptyForMissingDirectory() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("MissingCodexSessions-\(UUID().uuidString)", isDirectory: true)

    #expect(try CodexSessionFileDiscovery(sessionsDirectoryURL: root).discover().isEmpty)
}

@Test func tokenUsageUsesCodexCodingKeys() throws {
    let original = TokenUsage(
        inputTokens: 12,
        cachedInputTokens: 5,
        outputTokens: 3,
        reasoningOutputTokens: 1,
        totalTokens: 15
    )

    let encoded = try JSONEncoder().encode(original)
    let object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Int])

    #expect(object["input_tokens"] == 12)
    #expect(object["cached_input_tokens"] == 5)
    #expect(object["output_tokens"] == 3)
    #expect(object["reasoning_output_tokens"] == 1)
    #expect(object["total_tokens"] == 15)
    #expect(try JSONDecoder().decode(TokenUsage.self, from: encoded) == original)
}

@Test func codexUsageParserKeepsCumulativeSnapshotsWithoutDoubleCounting() throws {
    let contents =
        #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":100,"cached_input_tokens":20,"output_tokens":10,"reasoning_output_tokens":2,"total_tokens":110},"last_token_usage":{"input_tokens":100,"cached_input_tokens":20,"output_tokens":10,"reasoning_output_tokens":2,"total_tokens":110}}}}"#
        + "\n"
        + #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":125,"cached_input_tokens":25,"output_tokens":15,"reasoning_output_tokens":3,"total_tokens":140},"last_token_usage":{"input_tokens":25,"cached_input_tokens":5,"output_tokens":5,"reasoning_output_tokens":1,"total_tokens":30}}}}"#
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let usage = try CodexUsageParser().parse(fileAt: url)

    #expect(
        usage
            == TokenUsage(
                inputTokens: 125,
                cachedInputTokens: 25,
                outputTokens: 15,
                reasoningOutputTokens: 3,
                totalTokens: 140
            ))
}

@Test func codexUsageParserUsesLastUsageOnlyWhenCumulativeSnapshotIsMissing() {
    let contents =
        #"{"type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":4,"cached_input_tokens":1,"output_tokens":2,"reasoning_output_tokens":1,"total_tokens":6}}}}"#
        + "\n"
        + #"{"type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":3,"cached_input_tokens":1,"output_tokens":1,"reasoning_output_tokens":0,"total_tokens":4}}}}"#

    #expect(
        CodexUsageParser().parse(contents: contents)
            == TokenUsage(
                inputTokens: 7,
                cachedInputTokens: 2,
                outputTokens: 3,
                reasoningOutputTokens: 1,
                totalTokens: 10
            ))
}

@Test func codexDailyUsageUsesOnlyTimestampedEventDeltasFromRequestedDay() throws {
    let contents =
        #"{"timestamp":"2026-11-01T23:59:00Z","type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":90,"total_tokens":90}}}}"#
        + "\n"
        + #"{"timestamp":"2026-11-02T00:01:00Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":190,"total_tokens":190},"last_token_usage":{"input_tokens":10,"output_tokens":2,"total_tokens":12}}}}"#
        + "\n"
        + #"{"timestamp":"2026-11-02T10:00:00Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":230,"total_tokens":230},"last_token_usage":{"input_tokens":40,"output_tokens":5,"total_tokens":45}}}}"#
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day = ISO8601DateFormatter().date(from: "2026-11-02T12:00:00Z")!

    let usage = try CodexUsageParser().parseDailyUsage(fileAt: url, on: day, calendar: calendar)

    #expect(usage == TokenUsage(inputTokens: 50, outputTokens: 7, totalTokens: 57))
}

@Test func codexDailyUsageIsUnavailableWhenLogsHaveNoEventsForThatDay() throws {
    let contents = #"{"timestamp":"2026-11-01T23:59:00Z","type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":90,"total_tokens":90}}}}"#
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day = ISO8601DateFormatter().date(from: "2026-11-02T12:00:00Z")!

    #expect(try CodexUsageParser().parseDailyUsage(fileAt: url, on: day, calendar: calendar) == nil)
}

@Test func usageAnalyticsFiltersByLocalCalendarDayAndDeduplicatesEventIDs() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 5 * 60 * 60 + 30 * 60)!
    let date = ISO8601DateFormatter().date(from: "2026-11-02T19:00:00Z")!
    let event = UsageEvent(id: "same", date: date, provider: "Codex", model: "m", project: "/work/app", usage: TokenUsage(inputTokens: 8, outputTokens: 2, totalTokens: 10))
    let analytics = UsageAnalytics(events: [event, event], pricing: ModelPricingService(rates: [:]), calendar: calendar)
    let now = ISO8601DateFormatter().date(from: "2026-11-02T20:00:00Z")!
    let filtered = analytics.filtered(range: .today, now: now, customStart: now, customEnd: now)

    #expect(filtered.count == 1)
    #expect(analytics.total(filtered).totalTokens == 10)
    #expect(analytics.filtered(range: .yesterday, now: now, customStart: now, customEnd: now).isEmpty)
}

@Test func usageAnalyticsGroupsModelsProjectsAndDailyTrend() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day1 = ISO8601DateFormatter().date(from: "2026-11-01T10:00:00Z")!
    let day2 = ISO8601DateFormatter().date(from: "2026-11-02T10:00:00Z")!
    let events = [
        UsageEvent(id: "a", date: day1, provider: "Codex", model: "m1", project: "/work/a", usage: TokenUsage(inputTokens: 4, totalTokens: 4)),
        UsageEvent(id: "b", date: day2, provider: "Codex", model: nil, project: nil, usage: TokenUsage(outputTokens: 6, totalTokens: 6)),
    ]
    let analytics = UsageAnalytics(events: events, pricing: ModelPricingService(rates: [:]), calendar: calendar)

    #expect(analytics.models(events).first?.name == "Unknown model")
    #expect(analytics.projects(events).contains(where: { $0.name == "a" }))
    #expect(analytics.projects(events).contains(where: { $0.name == "Unassigned" }))
    let daily = analytics.daily(events, from: day1, through: day2)
    #expect(daily.count == 2)
    #expect(daily.map(\.usage.totalTokens) == [4, 6])
}

@Test func modelPricingUsesCachedRateAndKeepsMissingPricesUnavailable() {
    let pricing = ModelPricingService(rates: ["known": ModelRates(inputPerMillion: 2, outputPerMillion: 10, cachedInputPerMillion: 0.5, currency: "USD", source: "test fixture")])
    let usage = TokenUsage(inputTokens: 1_000_000, cachedInputTokens: 400_000, outputTokens: 100_000, totalTokens: 1_100_000)

    #expect(pricing.estimate(usage: usage, model: "known") == 2.4)
    #expect(pricing.estimate(usage: usage, model: "unknown") == nil)
}

@Test func suppliedRateCatalogIncludesDetectedCodexModel() {
    let pricing = ModelPricingService(rates: ModelPricingService.suppliedRateCatalog)
    let usage = TokenUsage(inputTokens: 1_000_000, cachedInputTokens: 200_000, outputTokens: 100_000)

    #expect(pricing.estimate(usage: usage, model: "gpt-6-luna") == 0.132)
}

@Test func usageAnalyticsReportsPartialCostAndUnknownModels() {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let events = [
        UsageEvent(id: "priced", date: date, provider: "Codex", model: " gpt-5.6-luna ", project: nil,
                   usage: TokenUsage(inputTokens: 1_000_000, cachedInputTokens: 200_000, outputTokens: 100_000)),
        UsageEvent(id: "unknown", date: date, provider: "Codex", model: "future-model", project: nil,
                   usage: TokenUsage(inputTokens: 500_000, outputTokens: 10_000)),
    ]
    let analytics = UsageAnalytics(
        events: events,
        pricing: ModelPricingService(rates: ModelPricingService.suppliedRateCatalog),
        calendar: .current
    )

    let estimate = analytics.costEstimate(events)
    #expect(estimate?.pricedCost == 0.284)
    #expect(estimate?.unknownModels == ["future-model"])
    #expect(estimate?.isComplete == false)
    #expect(analytics.estimate(events) == nil)
}

@Test func analyticsGroupsModelsAndCostsAcrossProvidersIndependently() {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let rates: [String: ModelRates] = [
        "open-model": ModelRates(inputPerMillion: 1, outputPerMillion: 3, cachedInputPerMillion: 0.2, currency: "USD", source: "fixture", providerID: "openai", status: .verified),
        "claude-model": ModelRates(inputPerMillion: 2, outputPerMillion: 8, cachedInputPerMillion: 0.4, currency: "USD", source: "fixture", providerID: "anthropic", status: .verified),
    ]
    let events = [
        UsageEvent(id: "o", date: date, provider: "Codex", model: "open-model", project: nil, usage: TokenUsage(inputTokens: 1_000_000, cachedInputTokens: 500_000, outputTokens: 100_000)),
        UsageEvent(id: "a", date: date, provider: "Claude Code", model: "claude-model", project: nil, usage: TokenUsage(inputTokens: 1_000_000, cachedInputTokens: 500_000, outputTokens: 100_000)),
    ]
    let analytics = UsageAnalytics(events: events, pricing: ModelPricingService(rates: rates), calendar: .current)
    let groups = analytics.modelCosts(events)

    #expect(groups.count == 2)
    #expect(groups.first(where: { $0.providerID == "openai" })?.estimatedCost == 0.9)
    #expect(groups.first(where: { $0.providerID == "anthropic" })?.estimatedCost == 2.0)
}

@Test func modelIdentifierResolverUsesExactProviderAndVerifiedAliasOnly() {
    let rates = [
        "provider-model-2026-01-01": ModelRates(
            inputPerMillion: 1, outputPerMillion: 2, cachedInputPerMillion: 0.5,
            currency: "USD", source: "fixture", providerID: "openai",
            aliases: ["provider-model-latest"], status: .verified
        )
    ]
    let resolver = ModelIdentifierResolver(rates: rates)

    #expect(resolver.resolve(providerID: "openai", rawModelID: "provider-model-2026-01-01") == "provider-model-2026-01-01")
    #expect(resolver.resolve(providerID: "openai", rawModelID: "provider-model-latest") == "provider-model-2026-01-01")
    #expect(resolver.resolve(providerID: "anthropic", rawModelID: "provider-model-latest") == nil)
    #expect(resolver.resolve(providerID: "openai", rawModelID: "provider-model-2026-01-02") == nil)
}

@Test func claudeParserExtractsOnlyUsageMetadataAndSessionIdentity() throws {
    let contents = #"{"type":"assistant","uuid":"msg-1","sessionId":"session-1","timestamp":"2026-11-08T10:00:00.000Z","message":{"role":"assistant","model":"claude-opus-5-5","usage":{"input_tokens":100,"output_tokens":40,"cache_read_input_tokens":200,"cache_creation_input_tokens":50,"cache_creation":{"ephemeral_5m_input_tokens":30,"ephemeral_1h_input_tokens":20}}}}"#
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let events = try ClaudeUsageParser().parseEvents(fileAt: url)
    #expect(events.count == 1)
    #expect(events[0].providerID == "anthropic")
    #expect(events[0].codingAgent == "Claude Code")
    #expect(events[0].model == "claude-opus-5-5")
    #expect(events[0].sessionID == "session-1")
    #expect(events[0].usage.inputTokens == 100)
    #expect(events[0].usage.cachedInputTokens == 200)
    #expect(events[0].usage.cacheCreation5mInputTokens == 30)
    #expect(events[0].usage.cacheCreation1hInputTokens == 20)
    #expect(events[0].usage.cacheCreationUnknownTTLInputTokens == 0)
    #expect(events[0].usage.outputTokens == 40)
    #expect(events[0].usage.totalTokens == 390)
}

@Test func claudeParserMarksAggregateCacheWritesWithoutTTLUnpriceable() throws {
    let contents = #"{"type":"assistant","uuid":"msg-2","sessionId":"session-2","timestamp":"2026-11-08T10:00:00Z","message":{"model":"claude-sonnet-5-5","usage":{"input_tokens":10,"output_tokens":5,"cache_creation_input_tokens":12,"cache_read_input_tokens":8}}}"#
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let event = try ClaudeUsageParser().parseEvents(fileAt: url).first
    #expect(event?.usage.cacheCreationUnknownTTLInputTokens == 12)
    #expect(ModelPricingService(rates: ModelPricingService.suppliedRateCatalog)
        .estimate(usage: event!.usage, model: event!.model!, providerID: "anthropic") == nil)
}

@Test func claudeParserDeduplicatesRepeatedAssistantMessageAndIgnoresOtherRecords() throws {
    let assistant = #"{"type":"assistant","uuid":"same-message","sessionId":"session-3","timestamp":"2026-11-08T10:00:00Z","message":{"model":"claude-opus-5-5","usage":{"input_tokens":10,"output_tokens":4}}}"#
    let contents = #"{"type":"user","uuid":"user-message","timestamp":"2026-11-08T09:59:00Z","message":{"role":"user"}}"# + "\n" + assistant + "\n" + assistant
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let events = try ClaudeUsageParser().parseEvents(fileAt: url)
    #expect(events.count == 1)
    #expect(events[0].usage.inputTokens == 10)
    #expect(events[0].usage.outputTokens == 4)
}

@Test func claudeSessionDiscoveryFindsJSONLWithoutReadingOtherFiles() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("ClaudeUsageFixture-\(UUID().uuidString)", isDirectory: true)
    let project = root.appendingPathComponent("projects/project-key", isDirectory: true)
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let transcript = project.appendingPathComponent("session-123.jsonl")
    let other = project.appendingPathComponent("settings.json")
    try Data().write(to: transcript)
    try Data().write(to: other)

    let found = try ClaudeSessionFileDiscovery(projectsDirectoryURL: root.appendingPathComponent("projects")).discover()
    #expect(found.map(\.lastPathComponent) == ["session-123.jsonl"])
}

@Test func claudeUsagePricesCacheReadsAndBothWriteTTLsSeparately() {
    let usage = TokenUsage(inputTokens: 500_000, cachedInputTokens: 500_000, outputTokens: 50_000,
                           cacheCreation5mInputTokens: 100_000, cacheCreation1hInputTokens: 200_000)
    let rates = ModelPricingService.suppliedRateCatalog
    let service = ModelPricingService(rates: rates)
    #expect(ModelIdentifierResolver(rates: rates).resolve(providerID: "anthropic", rawModelID: "claude-opus-5-5") == "claude-opus-5-5")
    #expect(service.estimate(usage: usage, model: "claude-opus-5-5", providerID: "anthropic") == 5.2)
    #expect(service.estimate(usage: usage, model: "claude-opus-5-5", providerID: "openai") == nil)
}

@Test func claudeHaikuLongContextUsesOfficialTieredRates() {
    let service = ModelPricingService(rates: ModelPricingService.suppliedRateCatalog)
    let usage = TokenUsage(inputTokens: 100_001, outputTokens: 1)
    #expect(service.estimate(usage: usage, model: "claude-haiku-5-5", providerID: "anthropic") == 0.050003)
}

@Test func claudeParserIgnoresMalformedUnsupportedAndMissingUsageRecords() throws {
    let unsupported = #"{"type":"user","uuid":"user-1","timestamp":"2026-11-08T10:00:00Z","message":{"role":"user","model":"claude-opus-5-5"}}"#
    let noUsage = #"{"type":"assistant","uuid":"assistant-no-usage","sessionId":"session-4","timestamp":"2026-11-08T10:01:00Z","message":{"model":"claude-opus-5-5"}}"#
    let malformed = #"{"type":"assistant","message":{"model": "unterminated"}"#
    let url = try temporaryJSONL(unsupported + "\n" + noUsage + "\n" + malformed)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    #expect(try ClaudeUsageParser().parseEvents(fileAt: url).isEmpty)
}

@Test func claudeParserUsesFilenameSessionIDAndParsesTimestamp() throws {
    let content = #"{"type":"assistant","uuid":"message-1","timestamp":"2026-11-08T10:00:00.250Z","message":{"model":"claude-sonnet-5-5","usage":{"input_tokens":4,"output_tokens":2}}}"#
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("ClaudeSessionFixture-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("session-fallback.jsonl")
    try content.write(to: url, atomically: true, encoding: .utf8)

    let event = try ClaudeUsageParser().parseEvents(fileAt: url).first
    let expectedFormatter = ISO8601DateFormatter()
    expectedFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    #expect(event?.sessionID == "session-fallback")
    #expect(event?.date == expectedFormatter.date(from: "2026-11-08T10:00:00.250Z"))
}

@Test func unifiedAnalyticsAggregatesCodexAndClaudePerProviderAndSession() {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let rates = ModelPricingService.suppliedRateCatalog
    let events = [
        UsageEvent(id: "codex-one", date: date, provider: "Codex", model: "gpt-6-luna", project: nil,
                   usage: TokenUsage(inputTokens: 1_000_000, outputTokens: 100_000), sessionID: "codex-session"),
        UsageEvent(id: "claude-one", date: date, provider: "Claude Code", model: "claude-sonnet-5-5", project: nil,
                   usage: TokenUsage(inputTokens: 1_000_000, outputTokens: 100_000), sessionID: "claude-session"),
    ]
    let analytics = UsageAnalytics(events: events, pricing: ModelPricingService(rates: rates), calendar: .current)
    #expect(analytics.total(events).inputTokens == 2_000_000)
    #expect(analytics.modelCosts(events).count == 2)
    #expect(analytics.sessionCosts(events).count == 2)
    #expect(analytics.sessionCosts(events).first(where: { $0.sessionID == "claude-session" })?.estimatedCost == 3)
    #expect(analytics.monthly(events).count == 1)
}

@Test func tokenUsageDecodesHistoricalRecordsWithoutCacheWriteFields() throws {
    let data = #"{"input_tokens":4,"cached_input_tokens":2,"output_tokens":1,"reasoning_output_tokens":0,"total_tokens":5}"#.data(using: .utf8)!
    let usage = try JSONDecoder().decode(TokenUsage.self, from: data)
    #expect(usage.cacheCreationInputTokens == 0)
    #expect(usage.totalTokens == 5)
}

@Test func unavailableCataloguePricingStaysUnavailable() {
    let rates = ["disabled": ModelRates(inputPerMillion: 1, outputPerMillion: 2,
        cachedInputPerMillion: nil, currency: "USD", source: "fixture", providerID: "openai",
        status: .unavailable)]
    let usage = TokenUsage(inputTokens: 1_000_000)
    let service = ModelPricingService(rates: rates)
    let event = UsageEvent(id: "disabled", date: Date(timeIntervalSince1970: 1_800_000_000),
        provider: "Codex", model: "disabled", project: nil, usage: usage)
    let analytics = UsageAnalytics(events: [event], pricing: service, calendar: .current)

    #expect(service.estimate(usage: usage, model: "disabled", providerID: "openai") == nil)
    #expect(analytics.estimate([event]) == nil)
    #expect(analytics.modelCosts([event]).first?.estimatedCost == nil)
    #expect(analytics.modelCosts([event]).first?.isModelKnown == true)
}

@Test func tokenUsageAndTrackerSaturateCountersAtIntegerMax() throws {
    var sum = TokenUsage(inputTokens: .max)
    sum.add(TokenUsage(inputTokens: 1))
    #expect(sum.inputTokens == .max)

    let tracker = try TokenTracker()
    let session = UUID()
    _ = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: .max, outputTokens: 10, totalTokens: .max), for: session)
    let reset = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: .max, outputTokens: 5, totalTokens: .max), for: session)
    #expect(reset.counterReset)
    #expect(tracker.accumulatedUsage(for: session).inputTokens == .max)
}

@Test func analyticsDailyMonthlyAndAllTimeCostsReconcileAtCalendarBoundaries() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let jan31 = calendar.date(from: DateComponents(year: 2026, month: 1, day: 31, hour: 23, minute: 59))!
    let feb1 = calendar.date(from: DateComponents(year: 2026, month: 2, day: 1, hour: 0, minute: 1))!
    let events = [
        UsageEvent(id: "jan", date: jan31, provider: "Codex", model: "metered", project: nil,
                   usage: TokenUsage(inputTokens: 1_000_000, totalTokens: 1_000_000), sessionID: "s1"),
        UsageEvent(id: "feb", date: feb1, provider: "Codex", model: "metered", project: nil,
                   usage: TokenUsage(inputTokens: 2_000_000, totalTokens: 2_000_000), sessionID: "s1"),
    ]
    let rates = ["metered": ModelRates(inputPerMillion: 1, outputPerMillion: 2,
        cachedInputPerMillion: nil, currency: "USD", source: "fixture", providerID: "openai", status: .verified)]
    let analytics = UsageAnalytics(events: events, pricing: ModelPricingService(rates: rates), calendar: calendar)

    let daily = analytics.daily(events, from: jan31, through: feb1)
    let monthly = analytics.monthly(events)
    #expect(daily.count == 2)
    #expect(daily.map(\.cost) == [1, 2])
    #expect(monthly.count == 2)
    #expect(monthly.map(\.cost) == [1, 2])
    #expect(analytics.estimate(events) == 3)
    #expect(analytics.sessionCosts(events).first?.estimatedCost == 3)
}

@Test @MainActor func dashboardProviderModelAndDateFiltersApplyToSelectedTotals() {
    let dashboard = DashboardModel(monitoringIntervalNanoseconds: 1)
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    dashboard.usageEvents = [
        UsageEvent(id: "codex", date: date, provider: "Codex", model: "gpt-6-luna", project: nil,
                   usage: TokenUsage(inputTokens: 10, totalTokens: 10)),
        UsageEvent(id: "claude", date: date, provider: "Claude Code", model: "claude-opus-5-5", project: nil,
                   usage: TokenUsage(inputTokens: 20, totalTokens: 20)),
    ]
    dashboard.usageRange = .allTime
    dashboard.providerFilter = "anthropic"
    #expect(dashboard.selectedUsageEvents.map(\.id) == ["claude"])
    #expect(dashboard.selectedUsage.inputTokens == 20)
    dashboard.providerFilter = "All providers"
    dashboard.modelFilter = "gpt-6-luna"
    #expect(dashboard.selectedUsageEvents.map(\.id) == ["codex"])
    #expect(dashboard.selectedUsage.inputTokens == 10)
}

@Test func usageAnalyticsCalculatesCostOnlyWhenEveryEventHasConfiguredPricing() {
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let known = UsageEvent(
        id: "known", date: date, provider: "Codex", model: "known", project: nil,
        usage: TokenUsage(inputTokens: 1_000_000, cachedInputTokens: 200_000, outputTokens: 100_000)
    )
    let unknown = UsageEvent(
        id: "unknown", date: date, provider: "Codex", model: "unknown", project: nil,
        usage: TokenUsage(inputTokens: 1, totalTokens: 1)
    )
    let pricing = ModelPricingService(rates: [
        "known": ModelRates(inputPerMillion: 2, outputPerMillion: 10, cachedInputPerMillion: 0.5, currency: "USD", source: "fixture")
    ])
    let analytics = UsageAnalytics(events: [known, unknown], pricing: pricing, calendar: .current)

    #expect(analytics.estimate([known]) == 2.7)
    #expect(analytics.estimate([known, unknown]) == nil)
    #expect(analytics.estimate([]) == nil)
}

@Test func codexUsageParserIgnoresOtherRecordsAndMalformedLines() {
    let contents =
        #"not json"# + "\n"
        + #"{"type":"response_item","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":999}}}}"#
        + "\n"
        + #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":7,"total_tokens":7}}}}"#

    #expect(CodexUsageParser().parse(contents: contents).inputTokens == 7)
}

@Test func codexUsageParserReadsModelFromThreadSettings() throws {
    let contents =
        #"{"timestamp":"2026-11-02T10:00:00Z","type":"event_msg","payload":{"type":"thread_settings_applied","thread_settings":{"model":"gpt-6-luna","cwd":"/work/agentpulse"}}}"#
        + "\n"
        + #"{"timestamp":"2026-11-02T10:01:00Z","type":"event_msg","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":12,"output_tokens":3,"total_tokens":15}}}}"#
    let url = try temporaryJSONL(contents)
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    let events = try CodexUsageParser().parseEvents(fileAt: url)

    #expect(events.count == 1)
    #expect(events[0].model == "gpt-6-luna")
    #expect(events[0].project == "/work/agentpulse")
}

@Test func codexUsageParserRejectsCompressedJSONL() throws {
    let url = try temporaryJSONL("", extension: "jsonl.zst")
    defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

    #expect(throws: CodexUsageParserError.unsupportedFileType) {
        try CodexUsageParser().parse(fileAt: url)
    }
}

@Test func tokenTrackerEmitsFirstSnapshotAsInitialDelta() throws {
    let tracker = try TokenTracker()
    let sessionID = UUID()
    let snapshot = TokenUsage(inputTokens: 12, outputTokens: 4, totalTokens: 16)

    let update = try tracker.recordCumulativeSnapshot(snapshot, for: sessionID)

    #expect(update.sessionID == sessionID)
    #expect(update.cumulativeUsage == snapshot)
    #expect(update.delta == snapshot)
    #expect(!update.counterReset)
}

@Test func tokenTrackerCalculatesDeltaForIncreasingSnapshot() throws {
    let tracker = try TokenTracker()
    let sessionID = UUID()
    _ = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 12, cachedInputTokens: 3, outputTokens: 4, totalTokens: 16),
        for: sessionID
    )

    let update = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 20, cachedInputTokens: 5, outputTokens: 9, totalTokens: 29),
        for: sessionID
    )

    #expect(
        update.delta
            == TokenUsage(
                inputTokens: 8, cachedInputTokens: 2, outputTokens: 5, totalTokens: 13
            ))
    #expect(!update.counterReset)
}

@Test func tokenTrackerIgnoresDuplicateSnapshot() throws {
    let tracker = try TokenTracker()
    let sessionID = UUID()
    let snapshot = TokenUsage(inputTokens: 12, outputTokens: 4, totalTokens: 16)
    _ = try tracker.recordCumulativeSnapshot(snapshot, for: sessionID)

    let update = try tracker.recordCumulativeSnapshot(snapshot, for: sessionID)

    #expect(update.delta == TokenUsage())
    #expect(!update.counterReset)
}

@Test func tokenTrackerKeepsIndependentSessionSnapshots() throws {
    let tracker = try TokenTracker()
    let firstSession = UUID()
    let secondSession = UUID()
    _ = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 20, totalTokens: 20), for: firstSession
    )
    _ = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 3, totalTokens: 3), for: secondSession
    )

    let update = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 7, totalTokens: 7), for: secondSession
    )

    #expect(update.delta == TokenUsage(inputTokens: 4, totalTokens: 4))
    #expect(!update.counterReset)
}

@Test func tokenTrackerReportsCounterResetAndStartsNewEpoch() throws {
    let tracker = try TokenTracker()
    let sessionID = UUID()
    _ = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 120, outputTokens: 30, totalTokens: 150),
        for: sessionID
    )
    let resetSnapshot = TokenUsage(inputTokens: 8, outputTokens: 2, totalTokens: 10)

    let update = try tracker.recordCumulativeSnapshot(resetSnapshot, for: sessionID)
    let nextUpdate = try tracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 11, outputTokens: 5, totalTokens: 16),
        for: sessionID
    )

    #expect(update.counterReset)
    #expect(update.delta == resetSnapshot)
    #expect(!nextUpdate.counterReset)
    #expect(nextUpdate.delta == TokenUsage(inputTokens: 3, outputTokens: 3, totalTokens: 6))
}

@Test func tokenTrackerRestoresSnapshotsAndAccumulatedUsageFromRepository() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("AgentPulseUsageTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let repository = try JSONUsageRepository(
        fileURL: directory.appendingPathComponent("usage.json"))
    let sessionID = UUID()
    let firstTracker = try TokenTracker(repository: repository)
    _ = try firstTracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 12, outputTokens: 4, totalTokens: 16), for: sessionID
    )

    let restoredTracker = try TokenTracker(repository: repository)
    let duplicate = try restoredTracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 12, outputTokens: 4, totalTokens: 16), for: sessionID
    )
    let increased = try restoredTracker.recordCumulativeSnapshot(
        TokenUsage(inputTokens: 15, outputTokens: 6, totalTokens: 21), for: sessionID
    )

    #expect(duplicate.delta == TokenUsage())
    #expect(increased.delta == TokenUsage(inputTokens: 3, outputTokens: 2, totalTokens: 5))
    #expect(
        restoredTracker.accumulatedUsage(for: sessionID)
            == TokenUsage(
                inputTokens: 15, outputTokens: 6, totalTokens: 21
            ))

}
