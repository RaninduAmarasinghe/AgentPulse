import AppKit
import SwiftUI
import Charts

/// A compact analytics companion to the full Usage page, backed by the same
/// DashboardModel and UsageAnalytics pipeline.
struct MenuBarView: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.openWindow) private var openWindow

    private let panelShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
    private let rowShape = RoundedRectangle(cornerRadius: 12, style: .continuous)
    private let quiet = Color.secondary
    private let green = Color(red: 0.32, green: 0.80, blue: 0.56)
    private let blue = Color(red: 0.36, green: 0.64, blue: 0.97)

    private var events: [UsageEvent] { model.selectedUsageEvents }
    private var usage: TokenUsage { model.selectedUsage }
    private var recentSessions: [AgentSessionDisplayModel] { Array(model.sessionDisplayModels.prefix(4)) }
    private var calendar: Calendar { .current }
    private var heatmapDays: [DailyUsage] {
        let end = calendar.startOfDay(for: .now)
        let start = calendar.date(byAdding: .day, value: -90, to: end) ?? end
        return model.analytics.daily(model.usageEvents, from: start, through: end)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    summary
                    heatmap
                    trend
                    breakdown("Models", groups: model.analytics.models(events), accent: blue)
                    breakdown("Projects", groups: model.analytics.projects(events), accent: green)
                    recentActivity
                }
                .padding(12)
            }
            .scrollIndicators(.automatic)
            .frame(height: 394)
            Divider()
            footer
        }
        .frame(width: 340)
        .background(.ultraThinMaterial, in: panelShape)
        .clipShape(panelShape)
        .overlay(panelShape.strokeBorder(.primary.opacity(0.08), lineWidth: 0.5))
        .task { model.start() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(green)
                    .frame(width: 30, height: 30)
                    .liquidGlassIcon(tint: green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("AgentPulse").font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 5) {
                        Circle().fill(model.scanError == nil ? green : .orange).frame(width: 6, height: 6)
                        Text("Monitoring")
                        if let scan = model.lastScanAt { Text("· \(scan.formatted(date: .omitted, time: .shortened))") }
                    }
                    .font(.system(size: 10)).foregroundStyle(quiet).lineLimit(1)
                }
                Spacer(minLength: 2)
                Picker("Date range", selection: $model.usageRange) {
                    ForEach([UsageDateRange.today, .yesterday, .last7Days, .last30Days, .last90Days, .allTime], id: \.self) { range in
                        Text(range.title).tag(range)
                    }
                }
                .labelsHidden().frame(width: 104)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
    }

    private var summary: some View {
        HStack(alignment: .top, spacing: 8) {
            card {
                VStack(alignment: .leading, spacing: 6) {
                    title("Agent usage", trailing: "CODEX · LOCAL")
                    Text(formatTokenCount(usage.totalTokens))
                        .font(.system(size: 20, weight: .semibold, design: .rounded)).foregroundStyle(blue).lineLimit(1).minimumScaleFactor(0.75)
                    HStack(spacing: 8) {
                        metric("IN", usage.inputTokens)
                        metric("OUT", usage.outputTokens)
                    }
                    HStack(spacing: 8) {
                        metric("CACHED", usage.cachedInputTokens)
                        metric("REASON", usage.reasoningOutputTokens)
                    }
                }
            }
            card {
                VStack(alignment: .leading, spacing: 6) {
                    title("Spending", trailing: "ESTIMATE")
                    if let cost = model.selectedEstimatedCost {
                        Text(formatEstimatedCost(cost))
                            .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(.orange).lineLimit(1).minimumScaleFactor(0.75)
                        Text("Local API-equivalent estimate.")
                            .font(.system(size: 10)).foregroundStyle(quiet).fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Unavailable")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(quiet).lineLimit(1).minimumScaleFactor(0.75)
                        Text("No automatic rate for this model.")
                            .font(.system(size: 10)).foregroundStyle(quiet).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var heatmap: some View {
        let days = heatmapDays
        let maxTokens = max(1, days.map { $0.usage.totalTokens }.max() ?? 0)
        let activeDays = days.filter { $0.usage.totalTokens > 0 }
        let busiest = activeDays.max { $0.usage.totalTokens < $1.usage.totalTokens }
        let selected = model.selectedHeatmapDate.flatMap { date in days.first { calendar.isDate($0.date, inSameDayAs: date) } }
        return card {
            VStack(alignment: .leading, spacing: 8) {
                title("Activity · 13 weeks", trailing: "\(activeDays.count) DAYS")
                HStack(alignment: .top, spacing: 3) {
                    ForEach(0..<13, id: \.self) { week in
                        VStack(spacing: 3) {
                            ForEach(0..<7, id: \.self) { weekday in
                                let index = week * 7 + weekday
                                if days.indices.contains(index) {
                                    let day = days[index]
                                    let tooltip = "\(day.date.formatted(date: .abbreviated, time: .omitted)) · \(formatTokenCount(day.usage.totalTokens)) tokens"
                                    heatmapCell(day, maximum: maxTokens, tooltip: tooltip)
                                } else { Color.clear.frame(maxWidth: .infinity).frame(height: 11) }
                            }
                        }
                    }
                }
                HStack(spacing: 4) {
                    Text("Busiest: \(busiest?.date.formatted(date: .abbreviated, time: .omitted) ?? "—")")
                    Spacer(minLength: 0)
                    if let selected {
                        Text("\(formatTokenCount(selected.usage.totalTokens)) tokens")
                    }
                }.font(.system(size: 9, design: .monospaced)).foregroundStyle(quiet).lineLimit(1)
            }
        }
    }

    private var trend: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("Usage trend").font(.system(size: 11, weight: .semibold))
                    Spacer(minLength: 0)
                    Picker("Metric", selection: $model.costTrend) {
                        Text("Tokens").tag(false); Text("Cost").tag(true)
                    }.pickerStyle(.segmented).frame(width: 112)
                }
                if model.costTrend && model.selectedEstimatedCost == nil {
                    Text("No automatic rate for one or more models.")
                        .font(.system(size: 10)).foregroundStyle(quiet).frame(height: 76, alignment: .center)
                } else {
                    Chart(model.trendDays) { day in
                        AreaMark(x: .value("Date", day.date), y: .value(model.costTrend ? "Cost" : "Tokens", model.costTrend ? (day.cost ?? 0) : Double(day.usage.totalTokens)))
                            .foregroundStyle(blue.opacity(0.14))
                        LineMark(x: .value("Date", day.date), y: .value(model.costTrend ? "Cost" : "Tokens", model.costTrend ? (day.cost ?? 0) : Double(day.usage.totalTokens)))
                            .foregroundStyle(model.costTrend ? .orange : blue).lineStyle(StrokeStyle(lineWidth: 1.5))
                    }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.abbreviated).day()).font(.system(size: 8)) } }
                    .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { AxisValueLabel().font(.system(size: 8)) } }
                    .frame(height: 82)
                }
            }
        }
    }

    private func breakdown(_ name: String, groups: [UsageGroup], accent: Color) -> some View {
        card {
            VStack(alignment: .leading, spacing: 7) {
                title(name, trailing: "\(groups.count)")
                if groups.isEmpty {
                    Text("No \(name.lowercased()) usage for this range.").font(.system(size: 10)).foregroundStyle(quiet)
                } else {
                    ForEach(groups.prefix(4)) { group in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Text(group.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                                if !group.provider.isEmpty { Text("· \(group.provider)").font(.system(size: 9)).foregroundStyle(quiet).lineLimit(1) }
                                Spacer(minLength: 2)
                                Text(formatTokenCount(group.usage.totalTokens)).font(.system(size: 9, design: .monospaced)).foregroundStyle(quiet)
                            }
                            GeometryReader { proxy in
                                Capsule().fill(.primary.opacity(0.1)).overlay(alignment: .leading) {
                                    Capsule().fill(accent).frame(width: max(2, proxy.size.width * min(1, group.percentage / 100)))
                                }
                            }.frame(height: 3)
                        }
                    }
                }
            }
        }
    }

    private var recentActivity: some View {
        card {
            VStack(alignment: .leading, spacing: 6) {
                title("Sessions", trailing: "RECENT")
                if recentSessions.isEmpty {
                    Text("No sessions recorded.").font(.system(size: 10)).foregroundStyle(quiet)
                } else {
                    ForEach(recentSessions) { session in
                        HStack(spacing: 6) {
                            Circle().fill(session.isActive ? green : quiet).frame(width: 5, height: 5)
                            Text(session.agentName).font(.system(size: 10, weight: .medium)).lineLimit(1)
                            Spacer(minLength: 0)
                            Text(session.durationLabel).font(.system(size: 9, design: .monospaced)).foregroundStyle(quiet)
                        }
                    }
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Label("Local only", systemImage: "lock.fill").font(.system(size: 9)).foregroundStyle(quiet)
            Spacer(minLength: 0)
            Button("Open Full Dashboard") {
                model.selectedSection = .overview
                openWindow(id: "dashboard")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
            .font(.system(size: 10, weight: .medium)).buttonStyle(.bordered).controlSize(.small).liquidGlassButton()
            Button { NSApplication.shared.terminate(nil) } label: { Image(systemName: "power") }
                .buttonStyle(.borderless).foregroundStyle(quiet).help("Quit AgentPulse")
        }.padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content().frame(maxWidth: .infinity, alignment: .leading).padding(8)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.primary.opacity(0.07), lineWidth: 0.5))
    }

    private func title(_ text: String, trailing: String) -> some View {
        HStack { Text(text).font(.system(size: 11, weight: .semibold)); Spacer(minLength: 3); Text(trailing).font(.system(size: 8, weight: .medium, design: .monospaced)).foregroundStyle(quiet).lineLimit(1) }
    }

    private func metric(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 7, weight: .medium, design: .monospaced)).foregroundStyle(quiet)
            Text(formatTokenCount(value)).font(.system(size: 9, weight: .medium, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.65)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func heatmapCell(_ day: DailyUsage, maximum: Int, tooltip: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        return shape
            .fill(heatColor(day.usage.totalTokens, max: maximum))
            .frame(maxWidth: .infinity)
            .frame(height: 11)
            .overlay(shape.stroke(isSelected(day.date) ? Color.primary : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
            .onTapGesture { model.selectedHeatmapDate = day.date }
            .help(tooltip)
    }

    private var statusText: String { model.lastScanAt.map { "Last scan \($0.formatted(date: .omitted, time: .shortened))" } ?? "Waiting for first scan" }
    private func isSelected(_ date: Date) -> Bool { model.selectedHeatmapDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false }
    private func heatColor(_ tokens: Int, max: Int) -> Color { tokens == 0 ? .primary.opacity(0.08) : green.opacity(0.2 + 0.8 * Double(tokens) / Double(max)) }
}

private extension View {
    @ViewBuilder
    func liquidGlassIcon(tint: Color?) -> some View {
        #if LIQUID_GLASS_SDK
        if #available(macOS 26.0, *) { self.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: 11)) }
        else { self.background(.thinMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous)) }
        #else
        self.background(.thinMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        #endif
    }

    @ViewBuilder
    func liquidGlassButton() -> some View {
        #if LIQUID_GLASS_SDK
        if #available(macOS 26.0, *) { self.buttonStyle(.glass) } else { self }
        #else
        self
        #endif
    }
}
