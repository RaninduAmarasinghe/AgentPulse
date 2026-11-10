import Foundation
import Combine

struct AgentUsageSnapshot: Sendable {
    let fileCount: Int
    let claudeFileCount: Int
    let events: [UsageEvent]
}

@MainActor
final class DashboardModel: ObservableObject {
    enum Section: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case sessions = "Sessions"
        case updates = "Updates"
        case settings = "Settings"

        var id: String { rawValue }
    }

    @Published var selectedSection: Section = .overview
    @Published var appearance: DashboardAppearance = .system
    @Published var sessions: [AgentSession] = []
    @Published var usageToday: TokenUsage?
    @Published var usageEvents: [UsageEvent] = []
    @Published var usageRange: UsageDateRange = .last30Days
    @Published var providerFilter = "All providers"
    @Published var modelFilter = "All models"
    @Published var customStart = Calendar.current.date(byAdding: .day, value: -29, to: .now) ?? .now
    @Published var customEnd = Date.now
    @Published var costTrend = false
    @Published var selectedHeatmapDate: Date?
    @Published var codexLogCount = 0
    @Published var claudeLogCount = 0
    @Published var lastScanAt: Date?
    @Published var isScanning = false
    @Published var scanError: String?
    @Published var persistenceNotice: String?
    @Published private(set) var latestRelease: AppRelease?
    @Published private(set) var updateCheckDate: Date?
    @Published private(set) var isCheckingForUpdates = false
    @Published private(set) var updateCheckError: String?

    var installedVersion: String { UpdateChecker.installedVersion }
    var updateAvailable: Bool {
        guard let latestRelease else { return false }
        return UpdateChecker.isNewer(latestRelease.tagName, than: installedVersion)
    }

    private var sessionManager: SessionManager?
    private var refreshTask: Task<Void, Never>?
    private var updateTask: Task<Void, Never>?
    private var lastUsageScanAt = Date.distantPast
    private let codexUsageCache = CodexUsageCache()
    private let claudeUsageCache = ClaudeUsageCache()
    private let monitoringIntervalNanoseconds: UInt64

    init(monitoringIntervalNanoseconds: UInt64 = 2_000_000_000) {
        self.monitoringIntervalNanoseconds = max(1, monitoringIntervalNanoseconds)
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

    var activeSessionDisplayModels: [AgentSessionDisplayModel] {
        let now = Date.now
        return activeSessions
            .map { AgentSessionDisplayModel(session: $0, asOf: now) }
            .sorted { $0.startedAt == $1.startedAt ? $0.id.uuidString < $1.id.uuidString : $0.startedAt < $1.startedAt }
    }

    var sessionDisplayModels: [AgentSessionDisplayModel] {
        let now = Date.now
        return sessions
            .map { AgentSessionDisplayModel(session: $0, asOf: now) }
            .sorted { $0.startedAt > $1.startedAt }
    }

    var completedSessions: [AgentSession] {
        sessions.filter { !$0.isActive }.sorted { $0.startedAt > $1.startedAt }
    }

    var completedSessionDisplayModels: [AgentSessionDisplayModel] {
        let now = Date.now
        return completedSessions.map { AgentSessionDisplayModel(session: $0, asOf: now) }
    }

    var activeAgentCount: Int { activeSessions.count }

    var monitoringIntervalDescription: String {
        let seconds = Double(monitoringIntervalNanoseconds) / 1_000_000_000
        return String(format: "%.1f SEC INTERVAL", seconds)
    }

    var todayDuration: TimeInterval {
        TimeTracker.duration(of: sessions, on: .now)
    }

    var analytics: UsageAnalytics { UsageAnalytics(events: usageEvents, pricing: ModelPricingService(rates: ModelPricingService.suppliedRateCatalog), calendar: .current) }
    var availableProviders: [String] { ["All providers"] + Array(Set(usageEvents.map(\.providerID))).sorted() }
    var availableModels: [String] { ["All models"] + Array(Set(usageEvents.compactMap(\.model))).sorted() }
    var selectedUsageEvents: [UsageEvent] {
        analytics.filtered(range: usageRange, now: .now, customStart: customStart, customEnd: customEnd).filter { event in
            (providerFilter == "All providers" || event.providerID == providerFilter)
                && (modelFilter == "All models" || event.model == modelFilter)
        }
    }
    var selectedUsage: TokenUsage { analytics.total(selectedUsageEvents) }
    var selectedEstimatedCost: Double? { analytics.estimate(selectedUsageEvents) }
    var selectedCostEstimate: CostEstimate? { analytics.costEstimate(selectedUsageEvents) }
    var modelCostGroups: [ModelCostGroup] { analytics.modelCosts(selectedUsageEvents) }
    var sessionCostGroups: [SessionCostGroup] { analytics.sessionCosts(selectedUsageEvents) }
    var providerCostTotals: [(provider: String, cost: Double)] {
        Dictionary(grouping: modelCostGroups.filter(\.isSupported), by: \.providerID)
            .map { ($0.key, $0.value.compactMap(\.estimatedCost).reduce(0, +)) }
            .sorted { $0.provider < $1.provider }
    }
    var todayEstimatedCost: Double? {
        analytics.estimate(usageEvents.filter { Calendar.current.isDateInToday($0.date) })
    }
    var todayCostEstimate: CostEstimate? {
        analytics.costEstimate(usageEvents.filter { Calendar.current.isDateInToday($0.date) })
    }
    var heatmapDays: [DailyUsage] {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: .now)
        let weekdayOffset = (calendar.component(.weekday, from: end) - calendar.firstWeekday + 7) % 7
        let currentWeek = calendar.date(byAdding: .day, value: -weekdayOffset, to: end) ?? end
        let start = calendar.date(byAdding: .day, value: -84, to: currentWeek) ?? currentWeek
        return analytics.daily(selectedUsageEvents, from: start, through: end)
    }
    var trendDays: [DailyUsage] {
        let calendar = Calendar.current, now = Date.now
        let bounds = usageRange == .custom
            ? (calendar.startOfDay(for: customStart), calendar.startOfDay(for: customEnd))
            : usageRange.bounds(now: now, calendar: calendar)
        let end = bounds.map { calendar.date(byAdding: .day, value: -1, to: $0.1)! } ?? calendar.startOfDay(for: now)
        let start = bounds?.0 ?? calendar.date(byAdding: .day, value: -89, to: end)!
        return analytics.daily(selectedUsageEvents, from: start, through: end)
    }

    func start() {
        guard refreshTask == nil else { return }
        updateTask = Task { [weak self] in
            await self?.checkForUpdates()
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 86_400_000_000_000) } catch { break }
                await self?.checkForUpdates()
            }
        }
        let pollingInterval = monitoringIntervalNanoseconds
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                do {
                    try await Task.sleep(nanoseconds: pollingInterval)
                } catch {
                    break
                }
            }
        }
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
        updateTask?.cancel()
        updateTask = nil
    }

    func checkForUpdates() async {
        guard !isCheckingForUpdates else { return }
        isCheckingForUpdates = true
        defer { isCheckingForUpdates = false }
        do {
            latestRelease = try await UpdateChecker.latestRelease()
            updateCheckError = nil
        } catch {
            updateCheckError = "Could not check for updates. Check your internet connection and try again."
        }
        updateCheckDate = .now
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
            let usageCache = codexUsageCache
            let claudeCache = claudeUsageCache
            let snapshot = try await Task.detached(priority: .utility) {
                let codexFiles = try CodexSessionFileDiscovery().discover()
                let claudeFiles = try ClaudeSessionFileDiscovery().discover()
                let events = try usageCache.load(files: codexFiles) + claudeCache.load(files: claudeFiles)
                return AgentUsageSnapshot(fileCount: codexFiles.count, claudeFileCount: claudeFiles.count, events: events)
            }.value
            usageEvents = snapshot.events
            let todayEvents = snapshot.events.filter { Calendar.current.isDateInToday($0.date) }
            usageToday = todayEvents.isEmpty ? nil : analytics.total(todayEvents)
            codexLogCount = snapshot.fileCount
            claudeLogCount = snapshot.claudeFileCount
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

func formatEstimatedCost(_ cost: Double) -> String {
    cost.formatted(.currency(code: "USD").precision(.fractionLength(2...4)))
}
