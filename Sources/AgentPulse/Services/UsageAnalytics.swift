import Foundation

struct UsageEvent: Identifiable, Equatable, Sendable {
    let id: String
    let date: Date
    let provider: String
    let model: String?
    let project: String?
    let usage: TokenUsage
}

/// Keeps parsed event snapshots for unchanged local rollout files between scans.
final class CodexUsageCache: @unchecked Sendable {
    private let lock = NSLock()
    private var snapshots: [String: (size: Int, modified: Date, events: [UsageEvent])] = [:]

    func load(files: [URL]) throws -> [UsageEvent] {
        lock.lock(); defer { lock.unlock() }
        let currentPaths = Set(files.map(\.path))
        snapshots = snapshots.filter { currentPaths.contains($0.key) }
        let parser = CodexUsageParser()
        for file in files {
            let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
            let size = attributes[.size] as? Int ?? -1
            let modified = attributes[.modificationDate] as? Date ?? .distantPast
            if let cached = snapshots[file.path], cached.size == size, cached.modified == modified { continue }
            snapshots[file.path] = (size, modified, try parser.parseEvents(fileAt: file))
        }
        return snapshots.values.flatMap(\.events).sorted { $0.date < $1.date }
    }
}

enum UsageDateRange: Hashable, CaseIterable, Identifiable {
    case today, yesterday, last7Days, last30Days, last90Days, allTime, custom
    var id: Self { self }
    var title: String {
        switch self {
        case .today: "Today"; case .yesterday: "Yesterday"; case .last7Days: "7 days"
        case .last30Days: "30 days"; case .last90Days: "90 days"; case .allTime: "All time"; case .custom: "Custom"
        }
    }
    func bounds(now: Date, calendar: Calendar) -> (Date, Date)? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .today: return (today, calendar.date(byAdding: .day, value: 1, to: today)!)
        case .yesterday:
            let start = calendar.date(byAdding: .day, value: -1, to: today)!
            return (start, today)
        case .last7Days, .last30Days, .last90Days:
            let days = self == .last7Days ? 7 : self == .last30Days ? 30 : 90
            return (calendar.date(byAdding: .day, value: -days + 1, to: today)!, calendar.date(byAdding: .day, value: 1, to: today)!)
        case .allTime: return nil
        case .custom: return nil
        }
    }
}

struct UsageGroup: Identifiable, Sendable {
    let id: String
    let name: String
    let provider: String
    let usage: TokenUsage
    let cost: Double?
    let percentage: Double
}

struct DailyUsage: Identifiable, Sendable {
    let date: Date
    let usage: TokenUsage
    let cost: Double?
    var id: Date { date }
}

struct CostEstimate: Equatable, Sendable {
    let pricedCost: Double
    let unknownModels: [String]
    var isComplete: Bool { unknownModels.isEmpty }
}

struct UsageAnalytics {
    let events: [UsageEvent]
    let pricing: ModelPricingService
    let calendar: Calendar

    init(events: [UsageEvent], pricing: ModelPricingService, calendar: Calendar) {
        var seen = Set<String>()
        self.events = events.filter { seen.insert($0.id).inserted }
        self.pricing = pricing
        self.calendar = calendar
    }

    func filtered(range: UsageDateRange, now: Date, customStart: Date, customEnd: Date) -> [UsageEvent] {
        let bounds = range == .custom
            ? (calendar.startOfDay(for: customStart), calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: customEnd))!)
            : range.bounds(now: now, calendar: calendar)
        guard let bounds else { return events }
        return events.filter { $0.date >= bounds.0 && $0.date < bounds.1 }
    }

    func total(_ events: [UsageEvent]) -> TokenUsage { events.reduce(into: TokenUsage()) { $0.add($1.usage) } }

    func models(_ events: [UsageEvent]) -> [UsageGroup] {
        grouped(events, key: { $0.model ?? "Unknown model" }, provider: { $0.provider })
    }

    func projects(_ events: [UsageEvent]) -> [UsageGroup] {
        let buckets = Dictionary(grouping: events, by: { $0.project ?? "" })
        let totalTokens = max(1, total(events).totalTokens)
        return buckets.map { path, rows in
            let usage = total(rows)
            let name = path.isEmpty ? "Unassigned" : URL(fileURLWithPath: path).lastPathComponent
            return UsageGroup(id: path.isEmpty ? "unassigned" : path, name: name, provider: "", usage: usage, cost: estimate(rows), percentage: Double(usage.totalTokens) * 100 / Double(totalTokens))
        }.sorted { $0.usage.totalTokens > $1.usage.totalTokens }
    }

    func daily(_ events: [UsageEvent], from start: Date, through end: Date) -> [DailyUsage] {
        let first = calendar.startOfDay(for: start), last = calendar.startOfDay(for: end)
        var totals: [Date: TokenUsage] = [:]
        var eventsByDay: [Date: [UsageEvent]] = [:]
        for event in events {
            let day = calendar.startOfDay(for: event.date)
            var value = totals[day] ?? TokenUsage(); value.add(event.usage); totals[day] = value
            eventsByDay[day, default: []].append(event)
        }
        var result: [DailyUsage] = [], day = first
        while day <= last {
            let usage = totals[day] ?? TokenUsage()
            result.append(DailyUsage(date: day, usage: usage, cost: estimate(eventsByDay[day] ?? [])))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
            day = next
        }
        return result
    }

    func estimate(_ events: [UsageEvent]) -> Double? {
        guard !events.isEmpty else { return nil }
        return costEstimate(events).flatMap { $0.isComplete ? $0.pricedCost : nil }
    }

    func costEstimate(_ events: [UsageEvent]) -> CostEstimate? {
        guard !events.isEmpty else { return nil }
        var sum = 0.0
        var unknown = Set<String>()
        for event in events {
            guard let model = event.model,
                  let resolved = pricing.resolvedModelID(model),
                  let cost = pricing.estimate(usage: event.usage, model: resolved) else {
                unknown.insert(event.model ?? "Unknown model (metadata missing)")
                continue
            }
            sum += cost
        }
        return CostEstimate(pricedCost: sum, unknownModels: unknown.sorted())
    }

    private func grouped(_ events: [UsageEvent], key: (UsageEvent) -> String, provider: (UsageEvent) -> String) -> [UsageGroup] {
        let groups = Dictionary(grouping: events, by: key)
        let totalTokens = max(1, total(events).totalTokens)
        return groups.map { name, rows in
            let usage = total(rows)
            return UsageGroup(id: name, name: name, provider: rows.map(provider).first(where: { !$0.isEmpty }) ?? "", usage: usage, cost: estimate(rows), percentage: Double(usage.totalTokens) * 100 / Double(totalTokens))
        }.sorted { $0.usage.totalTokens > $1.usage.totalTokens }
    }
}
