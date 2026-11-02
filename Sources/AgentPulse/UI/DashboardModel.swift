import Foundation
import Combine

struct CodexUsageSnapshot: Sendable {
    let fileCount: Int
    let usage: TokenUsage
}

@MainActor
final class DashboardModel: ObservableObject {
    enum Section: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case sessions = "Sessions"
        case usage = "Usage"

        var id: String { rawValue }
    }

    @Published var selectedSection: Section = .overview
    @Published var sessions: [AgentSession] = []
    @Published var codexUsage = TokenUsage()
    @Published var codexLogCount = 0
    @Published var lastScanAt: Date?
    @Published var isScanning = false
    @Published var scanError: String?
    @Published var persistenceNotice: String?

    private var sessionManager: SessionManager?
    private var refreshTask: Task<Void, Never>?
    private var lastUsageScanAt = Date.distantPast

    init() {
        do {
            sessionManager = try SessionManager(repository: JSONSessionRepository())
            sessions = sessionManager?.allSessions ?? []
        } catch {
            persistenceNotice = "Session history could not be loaded. New activity will be kept in memory."
            sessionManager = try? SessionManager()
        }
    }

    var activeSessions: [AgentSession] {
        sessions.filter(\.isActive)
    }

    var completedSessions: [AgentSession] {
        sessions.filter { !$0.isActive }.sorted { $0.startedAt > $1.startedAt }
    }

    var activeAgentCount: Int { activeSessions.count }

    var todayDuration: TimeInterval {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return sessions.reduce(0) { total, session in
            let end = session.endedAt ?? session.lastObservedAt
            guard end >= today else { return total }
            let start = max(session.startedAt, today)
            return total + max(0, end.timeIntervalSince(start))
        }
    }

    func start() {
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                do {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                } catch {
                    break
                }
            }
        }
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    func refresh() async {
        guard !isScanning else { return }
        isScanning = true
        defer { isScanning = false }

        do {
            let detected = try await Task.detached(priority: .utility) {
                try AgentDetector().detectAgents()
            }.value
            let events = try sessionManager?.synchronize(with: detected) ?? []
            sessions = sessionManager?.allSessions ?? events.compactMap { event in
                if case .started(let session) = event { return session }
                return nil
            }
            lastScanAt = .now
            scanError = nil
        } catch {
            scanError = error.localizedDescription
        }

        guard Date.now.timeIntervalSince(lastUsageScanAt) >= 30 else { return }
        lastUsageScanAt = .now
        do {
            let snapshot = try await Task.detached(priority: .utility) {
                let files = try CodexSessionFileDiscovery().discover()
                let parser = CodexUsageParser()
                var usage = TokenUsage()
                for file in files {
                    usage.add(try parser.parse(fileAt: file))
                }
                return CodexUsageSnapshot(fileCount: files.count, usage: usage)
            }.value
            codexUsage = snapshot.usage
            codexLogCount = snapshot.fileCount
        } catch {
            persistenceNotice = "Codex usage logs could not be read. Session monitoring is still active."
        }
    }
}

func formatDuration(_ duration: TimeInterval) -> String {
    let seconds = max(0, Int(duration))
    let hours = seconds / 3_600
    let minutes = (seconds % 3_600) / 60
    let remainder = seconds % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, remainder)
    }
    return String(format: "%02d:%02d", minutes, remainder)
}

func formatTokenCount(_ count: Int) -> String {
    count.formatted(.number.locale(Locale(identifier: "en_US")))
}
