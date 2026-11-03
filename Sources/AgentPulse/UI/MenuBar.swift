import AppKit
import SwiftUI
import Charts

struct MenuBarView: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.openWindow) private var openWindow
    @State private var range: UsageDateRange = .today
    @State private var showCost = false

    private let panel = Color(red: 0.064, green: 0.075, blue: 0.091)
    private let cardFill = Color.white.opacity(0.055)
    private let line = Color.white.opacity(0.11)
    private let muted = Color(red: 0.59, green: 0.64, blue: 0.70)
    private let blue = Color(red: 0.36, green: 0.64, blue: 0.97)
    private let green = Color(red: 0.32, green: 0.80, blue: 0.56)

    private var analytics: UsageAnalytics { model.analytics }
    private var events: [UsageEvent] {
        analytics.filtered(range: range, now: .now, customStart: model.customStart, customEnd: model.customEnd)
    }
    private var usage: TokenUsage { analytics.total(events) }
    private var cost: Double? { analytics.estimate(events) }
    private var cachePercent: Int {
        guard usage.inputTokens > 0 else { return 0 }
        return Int((Double(usage.cachedInputTokens) * 100 / Double(usage.inputTokens)).rounded())
    }
    private var currentModel: String? { events.max(by: { $0.date < $1.date })?.model }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(line).frame(height: 1)
            ScrollView(.vertical) {
                VStack(spacing: 9) {
                    HStack(alignment: .top, spacing: 9) {
                        codexCard
                        spendingCard
                    }
                    nowCard
                    trendCard
                    HStack(alignment: .top, spacing: 9) {
                        breakdownCard("Models", groups: analytics.models(events), accent: blue)
                        breakdownCard("Projects", groups: analytics.projects(events), accent: green)
                    }
                    activityCard
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
            }
            .scrollIndicators(.visible)
            // A MenuBarExtra window is sized from the view's fitting size. A
            // max-height-only ScrollView has no intrinsic height there, which
            // collapses this middle region to zero and leaves only header/footer.
            .frame(height: 294)
            Rectangle().fill(line).frame(height: 1)
            footer
        }
        .frame(width: 700, height: 383)
        .background(.ultraThinMaterial)
        .background(panel.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(line, lineWidth: 1))
        .foregroundStyle(.white.opacity(0.94))
        .preferredColorScheme(.dark)
        .task { model.start() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Picker("Date range", selection: $range) {
                ForEach([UsageDateRange.today, .yesterday, .last7Days, .last30Days, .last90Days, .allTime], id: \.self) { value in
                    Text(rangeTitle(value)).tag(value)
                }
            }
            .labelsHidden()
            .frame(width: 140)
            Text(Date.now.formatted(date: .complete, time: .omitted))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(muted)
            Spacer()
            Circle().fill(model.scanError == nil ? green : .orange).frame(width: 6, height: 6)
            Text(model.isScanning ? "Updating" : "Live")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(muted)
            if let scan = model.lastScanAt {
                Text("·  \(scan.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(muted)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 9)
        .background(panel.opacity(0.74))
    }

    private var codexCard: some View {
        card {
            VStack(alignment: .leading, spacing: 7) {
                cardTitle("Codex", trailing: "LOCAL USAGE")
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(formatTokenCount(usage.totalTokens)).font(.system(size: 21, weight: .semibold, design: .rounded)).foregroundStyle(blue).lineLimit(1).minimumScaleFactor(0.75)
                    Text("tokens").font(.system(size: 10)).foregroundStyle(muted)
                    Spacer(minLength: 0)
                    Text("Quota unavailable").font(.system(size: 9)).foregroundStyle(muted)
                }
                HStack(spacing: 12) {
                    smallMetric("INPUT", usage.inputTokens)
                    smallMetric("OUTPUT", usage.outputTokens)
                    smallMetric("CACHED", usage.cachedInputTokens)
                    smallMetric("REASONING", usage.reasoningOutputTokens)
                }
                Text(events.isEmpty
                    ? "No local Codex usage records were found for this range."
                    : "Subscription quota is not provided by local usage logs.")
                    .font(.system(size: 9)).foregroundStyle(muted).lineLimit(1)
            }
        }
    }

    private var spendingCard: some View {
        card {
            VStack(alignment: .leading, spacing: 7) {
                cardTitle("Spending", trailing: cost == nil ? "UNAVAILABLE" : "ESTIMATED")
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(cost.map { String(format: "$%.4f", $0) } ?? "Unavailable")
                        .font(.system(size: 21, weight: .semibold, design: .rounded)).foregroundStyle(cost == nil ? muted : green).lineLimit(1).minimumScaleFactor(0.72)
                    Spacer(minLength: 2)
                    Text("API value \(cost.map { String(format: "$%.4f", $0) } ?? "Unavailable")")
                        .font(.system(size: 9)).foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.7)
                }
                HStack(spacing: 14) {
                    HStack(spacing: 4) { Image(systemName: "number"); Text("\(formatTokenCount(usage.totalTokens)) tokens") }
                    Spacer()
                    Text("Cache \(usage.inputTokens > 0 ? "\(cachePercent)%" : "Unavailable")")
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(muted)
                Text(cost == nil ? "No verified model pricing configured · actual billing unavailable" : "Estimated local model value · actual billing unavailable")
                    .font(.system(size: 9)).foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.75)
            }
        }
    }

    private var nowCard: some View {
        card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    cardTitle("Now", trailing: model.activeAgentCount > 0 ? "ACTIVE" : "IDLE", trailingColor: model.activeAgentCount > 0 ? green : muted)
                    HStack(spacing: 6) {
                        Text(model.activeSessionDisplayModels.first?.agentName ?? "No agent detected")
                            .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        if let currentModel {
                            Text(currentModel).font(.system(size: 10, design: .monospaced)).foregroundStyle(muted).lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 8)
                compactMeter(active: model.activeAgentCount > 0)
                Divider().frame(height: 30).overlay(line)
                metricStack("TOKENS TODAY", formatTokenCount(analytics.total(analytics.filtered(range: .today, now: .now, customStart: model.customStart, customEnd: model.customEnd)).totalTokens))
                metricStack("COST", analytics.estimate(analytics.filtered(range: .today, now: .now, customStart: model.customStart, customEnd: model.customEnd)).map { String(format: "$%.4f", $0) } ?? "Unavailable")
            }
        }
    }

    private var trendCard: some View {
        card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("Trend").font(.system(size: 11, weight: .semibold))
                    Text(rangeTitle(range)).font(.system(size: 9)).foregroundStyle(muted)
                    Spacer()
                    Text(showCost ? (cost.map { String(format: "$%.4f", $0) } ?? "Cost unavailable") : "\(formatTokenCount(usage.totalTokens)) tokens")
                        .font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(showCost ? green : blue)
                    Picker("Chart metric", selection: $showCost) {
                        Text("Tokens").tag(false); Text("Cost").tag(true)
                    }.pickerStyle(.segmented).frame(width: 112)
                }
                .frame(height: 21)
                if events.isEmpty {
                    Text("No local usage records are available for this range yet.")
                        .font(.system(size: 9)).foregroundStyle(muted)
                        .frame(maxWidth: .infinity, minHeight: 72, alignment: .center)
                } else if showCost && model.analytics.estimate(events) == nil {
                    Text("Cost data unavailable without configured model pricing.")
                        .font(.system(size: 9)).foregroundStyle(muted)
                        .frame(maxWidth: .infinity, minHeight: 72, alignment: .center)
                } else {
                    let days = dailyEvents
                    Chart(days) { day in
                        let value = showCost ? (day.cost ?? 0) : Double(day.usage.totalTokens)
                        BarMark(x: .value("Date", day.date), y: .value(showCost ? "Cost" : "Tokens", value))
                            .foregroundStyle((showCost ? green : blue).opacity(0.82)).cornerRadius(2)
                    }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 6)) { value in AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: true).font(.system(size: 8)).foregroundStyle(muted) } }
                    .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in AxisValueLabel().font(.system(size: 8)).foregroundStyle(muted) } }
                    .chartPlotStyle { plotArea in
                        plotArea.background((showCost ? green : blue).opacity(0.035))
                    }
                    .frame(maxWidth: .infinity, minHeight: 72, maxHeight: 88)
                }
            }
        }
    }

    private var dailyEvents: [DailyUsage] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let end = range == .yesterday ? (calendar.date(byAdding: .day, value: -1, to: today) ?? today) : today
        let count: Int = switch range {
        case .today, .yesterday: 1
        case .last7Days: 7
        case .last30Days: 30
        case .last90Days, .allTime: 90
        case .custom: 30
        }
        let start = calendar.date(byAdding: .day, value: -(count - 1), to: end) ?? end
        return analytics.daily(events, from: start, through: end)
    }

    private func breakdownCard(_ title: String, groups: [UsageGroup], accent: Color) -> some View {
        card {
            VStack(alignment: .leading, spacing: 7) {
                cardTitle(title, trailing: "\(groups.count)")
                if groups.isEmpty {
                    Text("No \(title.lowercased()) usage for this range.").font(.system(size: 10)).foregroundStyle(muted).frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                } else {
                    ForEach(groups.prefix(4)) { group in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Text(group.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                                Spacer(minLength: 2)
                                Text(formatTokenCount(group.usage.totalTokens)).font(.system(size: 9, design: .monospaced)).foregroundStyle(muted).lineLimit(1)
                                Text(group.cost.map { String(format: "$%.3f", $0) } ?? "—").font(.system(size: 9, design: .monospaced)).foregroundStyle(group.cost == nil ? muted : green).frame(width: 52, alignment: .trailing)
                            }
                            GeometryReader { geometry in
                                Capsule().fill(line).overlay(alignment: .leading) {
                                    Capsule().fill(accent).frame(width: max(2, geometry.size.width * min(1, group.percentage / 100)))
                                }
                            }.frame(height: 3)
                        }
                    }
                }
            }
        }
    }

    private var activityCard: some View {
        let start = Calendar.current.date(byAdding: .day, value: -90, to: Calendar.current.startOfDay(for: .now)) ?? .now
        let days = analytics.daily(model.usageEvents, from: start, through: .now)
        let maximum = max(1, days.map { $0.usage.totalTokens }.max() ?? 0)
        let active = days.filter { $0.usage.totalTokens > 0 }
        let busiest = active.max { $0.usage.totalTokens < $1.usage.totalTokens }
        let heatColumns = Array(days.suffix(91)).chunked(into: 7)
        let activityEvents = model.usageEvents.filter { $0.date >= start }
        let selectedDay = model.selectedHeatmapDate.flatMap { selected in
            days.first { Calendar.current.isDate($0.date, inSameDayAs: selected) }
        }
        return card {
            VStack(alignment: .leading, spacing: 7) {
                cardTitle("Activity", trailing: "LAST 13 WEEKS", trailingColor: green)
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(Array(heatColumns.enumerated()), id: \.offset) { _, column in
                        VStack(spacing: 3) {
                            ForEach(column) { day in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(day.usage.totalTokens == 0 ? line : green.opacity(0.18 + 0.82 * Double(day.usage.totalTokens) / Double(maximum)))
                                    .frame(maxWidth: .infinity).frame(height: 11)
                                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(isSelected(day.date) ? .white : .clear, lineWidth: 1))
                                    .contentShape(Rectangle())
                                    .onTapGesture { model.selectedHeatmapDate = day.date }
                                    .help("\(day.date.formatted(date: .abbreviated, time: .omitted)) · \(formatTokenCount(day.usage.totalTokens)) tokens")
                            }
                        }
                    }
                }
                HStack(spacing: 7) {
                    Text("\(active.count) active days")
                    Text("·")
                    Text("Busiest \(busiest?.date.formatted(date: .abbreviated, time: .omitted) ?? "—")")
                    Spacer(minLength: 2)
                    Text("13-week cost  \(analytics.estimate(activityEvents).map { String(format: "$%.4f", $0) } ?? "Unavailable")")
                }
                .font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.8)
                if let selectedDay {
                    Text("\(selectedDay.date.formatted(date: .abbreviated, time: .omitted))  ·  \(formatTokenCount(selectedDay.usage.totalTokens)) tokens  ·  \(selectedDay.cost.map { String(format: "$%.4f", $0) } ?? "Cost unavailable")")
                        .font(.system(size: 9, design: .monospaced)).foregroundStyle(.white.opacity(0.82)).lineLimit(1)
                }
            }
        }
    }

    private func isSelected(_ date: Date) -> Bool {
        model.selectedHeatmapDate.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
    }

    private var footer: some View {
        HStack(spacing: 9) {
            Label("Local only", systemImage: "lock.fill").font(.system(size: 9)).foregroundStyle(muted)
            Spacer()
            Button {
                openWindow(id: "dashboard")
                NSApplication.shared.activate(ignoringOtherApps: true)
            } label: {
                Text("Open Full Dashboard").font(.system(size: 10, weight: .medium)).padding(.horizontal, 9).padding(.vertical, 5)
            }.buttonStyle(.plain).background(blue.opacity(0.15), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            Button { NSApplication.shared.terminate(nil) } label: {
                Image(systemName: "power").font(.system(size: 10)).frame(width: 25, height: 24)
            }.buttonStyle(.plain).foregroundStyle(muted).help("Quit AgentPulse")
        }
        .padding(.horizontal, 13).padding(.vertical, 7)
        .background(panel.opacity(0.74))
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(cardFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(line, lineWidth: 1))
    }

    private func cardTitle(_ title: String, trailing: String, trailingColor: Color? = nil) -> some View {
        HStack {
            Text(title).font(.system(size: 11, weight: .semibold))
            Spacer(minLength: 4)
            Text(trailing).font(.system(size: 8, weight: .medium, design: .monospaced)).tracking(0.25).foregroundStyle(trailingColor ?? muted).lineLimit(1)
        }
    }

    private func smallMetric(_ title: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 7, weight: .medium, design: .monospaced)).foregroundStyle(muted).lineLimit(1)
            Text(formatTokenCount(value)).font(.system(size: 10, weight: .medium, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metricStack(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 7, weight: .medium, design: .monospaced)).foregroundStyle(muted)
            Text(value).font(.system(size: 9, weight: .medium, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.72)
        }.frame(maxWidth: 106, alignment: .leading)
    }

    private func compactMeter(active: Bool) -> some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0..<4, id: \.self) { index in
                Capsule().fill(active ? green.opacity(index == 2 ? 0.45 : 0.95) : line)
                    .frame(width: 3, height: CGFloat([7, 13, 10, 16][index]))
            }
        }.frame(width: 20, height: 20)
    }

    private func rangeTitle(_ value: UsageDateRange) -> String {
        switch value {
        case .last7Days: "Last 7 days"
        case .last30Days: "Last 30 days"
        case .last90Days: "Last 90 days"
        default: value.title
        }
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [] }
        return stride(from: 0, to: count, by: size).map { start in
            Array(self[start..<Swift.min(start + size, count)])
        }
    }
}
