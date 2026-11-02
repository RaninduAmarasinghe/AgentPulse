import SwiftUI
import Charts

struct DashboardView: View {
    @ObservedObject var model: DashboardModel

    private let background = Color(red: 0.055, green: 0.067, blue: 0.078)
    private let panel = Color(red: 0.085, green: 0.101, blue: 0.117)
    private let rule = Color(red: 0.17, green: 0.20, blue: 0.22)
    private let secondary = Color(red: 0.58, green: 0.64, blue: 0.67)
    private let amber = Color(red: 0.95, green: 0.66, blue: 0.31)
    private let green = Color(red: 0.40, green: 0.83, blue: 0.61)
    private let blue = Color(red: 0.33, green: 0.64, blue: 0.96)

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 208)
            Rectangle().fill(rule).frame(width: 1)
            mainContent
        }
        .background(background)
        .foregroundStyle(Color.white.opacity(0.92))
        .preferredColorScheme(.dark)
        .task { model.start() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(amber)
                    .frame(width: 36, height: 36)
                    .background(amber.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text("AGENTPULSE").font(.system(size: 12, weight: .bold, design: .rounded)).tracking(1.3)
                    Text("LOCAL ACTIVITY LOG").font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(0.5).foregroundStyle(secondary)
                }
            }
            .padding(.horizontal, 18).padding(.top, 22).padding(.bottom, 34)

            Text("RECORDER")
                .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.4)
                .foregroundStyle(secondary).padding(.horizontal, 18).padding(.bottom, 8)

            ForEach(DashboardModel.Section.allCases) { section in
                Button { model.selectedSection = section } label: {
                    HStack(spacing: 11) {
                        Image(systemName: symbol(for: section)).font(.system(size: 13, weight: .medium)).frame(width: 17)
                        Text(section.rawValue).font(.system(size: 13, weight: .medium))
                        Spacer()
                        if section == .overview, model.activeAgentCount > 0 {
                            Text("\(model.activeAgentCount)").font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(amber)
                        }
                    }
                    .foregroundStyle(model.selectedSection == section ? .white : secondary)
                    .padding(.horizontal, 12).frame(height: 37)
                    .background(model.selectedSection == section ? panel : .clear, in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).padding(.horizontal, 10)
            }

            Spacer()
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    Circle().fill(model.scanError == nil ? green : amber).frame(width: 6, height: 6)
                    Text(model.scanError == nil ? "MONITORING" : "SCAN ISSUE")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.9)
                }
                Text(model.lastScanAt.map { "Last scan  \($0.formatted(date: .omitted, time: .shortened))" } ?? "Waiting for first scan")
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary)
            }
            .padding(.horizontal, 18).padding(.bottom, 20)
        }
        .background(Color.black.opacity(0.12))
    }

    @ViewBuilder private var mainContent: some View {
        switch model.selectedSection {
        case .overview: overview
        case .sessions: sessionsPage
        case .usage: usagePage
        }
    }

    private var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                overviewHeader
                metrics.padding(.top, 28)
                if let notice = model.persistenceNotice { noticeView(notice).padding(.top, 18) }
                if let error = model.scanError { noticeView("Process scan failed: \(error)").padding(.top, 10) }
            }
            .padding(.horizontal, 38).padding(.top, 32).padding(.bottom, 32)
            .frame(maxWidth: 1100, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var overviewHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Activity overview")
                    .font(.system(size: 25, weight: .semibold, design: .rounded))
                    .tracking(-0.6)
                Text("Your AI coding activity at a glance.")
                    .font(.system(size: 12)).foregroundStyle(secondary)
            }
            Spacer()
            scanButton
        }
    }

    private var metrics: some View {
        HStack(spacing: 0) {
            metric("ACTIVE SESSIONS", value: String(model.activeAgentCount), note: "logical sessions", tint: model.activeAgentCount > 0 ? green : .white)
            metric(
                "TOKENS TODAY",
                value: model.codexUsageToday.map { formatTokenCount($0.totalTokens) } ?? "—",
                note: model.codexUsageToday == nil ? "dated usage unavailable" : "Codex event usage",
                tint: amber
            )
            metric("ESTIMATED COST", value: "—", note: "model pricing unavailable", tint: .white)
        }
        .padding(.vertical, 20).background(panel.opacity(0.55))
        .overlay(alignment: .top) { Rectangle().fill(rule).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
    }

    private func metric(_ title: String, value: String, note: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.9).foregroundStyle(secondary)
            Text(value).font(.system(size: 24, weight: .medium, design: .monospaced)).tracking(-0.7).foregroundStyle(tint).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.75)
            Text(note).font(.system(size: 10)).foregroundStyle(secondary.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18)
        .overlay(alignment: .leading) { if title != "ACTIVE SESSIONS" { Rectangle().fill(rule).frame(width: 1).padding(.vertical, 3) } }
    }

    private var sessionsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader("Session log", detail: "AGENT · START · SESSION DURATION")
                if model.sessions.isEmpty {
                    emptyPage("No sessions recorded yet", detail: "Detected agent sessions are saved locally as they start and end.")
                } else {
                    VStack(spacing: 0) {
                        HStack {
                            columnTitle("AGENT", width: 170); columnTitle("STARTED", width: 190)
                            columnTitle("DURATION", width: 120); Spacer()
                        }.padding(.horizontal, 14).padding(.vertical, 11).background(panel)
                        ForEach(model.sessionDisplayModels) { session in
                            HStack {
                                HStack(spacing: 8) { Circle().fill(session.isActive ? green : secondary.opacity(0.6)).frame(width: 6, height: 6); Text(session.agentName).font(.system(size: 12, weight: .medium)) }.frame(width: 170, alignment: .leading)
                                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened)).frame(width: 190, alignment: .leading)
                                Text(session.durationLabel).foregroundStyle(amber).frame(width: 120, alignment: .leading)
                                Spacer()
                                Text(session.isActive ? "ACTIVE" : "ENDED").font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(session.isActive ? green : secondary)
                            }
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.white.opacity(0.78)).padding(.horizontal, 14).frame(height: 48)
                            Rectangle().fill(rule).frame(height: 1)
                        }
                    }.overlay(RoundedRectangle(cornerRadius: 7).stroke(rule, lineWidth: 1))
                }
            }
            .padding(.horizontal, 38).padding(.top, 32).frame(maxWidth: 1100, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var usagePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Usage analytics").font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(-0.6)
                        Text("REAL TOKEN EVENTS · LOCAL CODEX LOGS").font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1).foregroundStyle(secondary)
                    }
                    Spacer()
                    Picker("Date range", selection: $model.usageRange) {
                        ForEach(UsageDateRange.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().frame(width: 130)
                    scanButton
                }
                if model.usageRange == .custom {
                    HStack { DatePicker("From", selection: $model.customStart, displayedComponents: .date); DatePicker("Through", selection: $model.customEnd, displayedComponents: .date) }.font(.system(size: 11))
                }
                HStack(spacing: 12) {
                    usageCard("Agent usage", trailing: "CODEX · LOCAL", tokenTotal: model.selectedUsage.totalTokens) {
                        HStack(spacing: 0) {
                            usageBreakdown("INPUT", value: model.selectedUsage.inputTokens)
                            usageBreakdown("CACHED", value: model.selectedUsage.cachedInputTokens)
                            usageBreakdown("OUTPUT", value: model.selectedUsage.outputTokens)
                            usageBreakdown("REASONING", value: model.selectedUsage.reasoningOutputTokens)
                        }
                    }
                    usageCard("Spending", trailing: "ESTIMATES", tokenTotal: nil) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Unavailable").font(.system(size: 23, weight: .medium, design: .monospaced)).foregroundStyle(secondary)
                            Text("No verified model pricing or billing data is configured.").font(.system(size: 10)).foregroundStyle(secondary)
                            Text("Local tokens are not subscription quota or charges.").font(.system(size: 10)).foregroundStyle(secondary)
                        }.padding(.horizontal, 14)
                    }
                }
                heatmapSection
                trendSection
                HStack(alignment: .top, spacing: 12) {
                    groupsSection("Models", groups: model.analytics.models(model.selectedUsageEvents), empty: "Model identifiers are not recorded for these events.")
                    groupsSection("Projects", groups: model.analytics.projects(model.selectedUsageEvents), empty: "No usage records in this range.")
                }
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeading("Source coverage", trailing: "LOCAL DATA")
                    coverageRow(name: "Codex", detail: "Dated token deltas from rollout JSONL", state: model.codexLogCount > 0 ? "READING" : "NO LOGS", tint: model.codexLogCount > 0 ? green : secondary)
                    Rectangle().fill(rule).frame(height: 1)
                    coverageRow(name: "Claude Code", detail: "Session detection available; token usage unavailable", state: "TOKENS N/A", tint: secondary)
                    Rectangle().fill(rule).frame(height: 1)
                    sectionHeading("Now", trailing: "PROCESS SESSION STATUS")
                    if model.activeSessionDisplayModels.isEmpty {
                        Text("No agent sessions are currently detected.").font(.system(size: 11)).foregroundStyle(secondary).padding(.top, 2)
                    } else {
                        ForEach(model.activeSessionDisplayModels) { session in
                            HStack { Circle().fill(green).frame(width: 6, height: 6); Text(session.agentName).font(.system(size: 11, weight: .medium)); Text("Running · \(session.durationLabel)").font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary); Spacer(); Text("model · project · tokens unavailable").font(.system(size: 9)).foregroundStyle(secondary) }
                        }
                    }
                }.padding(15).background(panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
            }
            .padding(.horizontal, 32).padding(.top, 30).padding(.bottom, 28).frame(maxWidth: 1180, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func usageCard<Content: View>(_ title: String, trailing: String, tokenTotal: Int?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack { Text(title).font(.system(size: 13, weight: .semibold)); Spacer(); Text(trailing).font(.system(size: 8, weight: .medium, design: .monospaced)).tracking(0.7).foregroundStyle(secondary) }
            if let tokenTotal { Text(formatTokenCount(tokenTotal)).font(.system(size: 27, weight: .medium, design: .monospaced)).foregroundStyle(amber) }
            content()
        }.frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading).padding(15).background(panel.opacity(0.58), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
    }

    private var heatmapSection: some View {
        let days = model.heatmapDays
        let maxTokens = max(1, days.map { $0.usage.totalTokens }.max() ?? 0)
        return VStack(alignment: .leading, spacing: 13) {
            sectionHeading("Activity · last 13 weeks", trailing: "\(days.filter { $0.usage.totalTokens > 0 }.count) ACTIVE DAYS")
            HStack(alignment: .top, spacing: 3) {
                ForEach(0..<13) { week in
                    VStack(spacing: 3) {
                        ForEach(0..<7) { weekday in
                            let index = week * 7 + weekday
                            if days.indices.contains(index) {
                                let day = days[index]
                                RoundedRectangle(cornerRadius: 2).fill(heatColor(day.usage.totalTokens, maximum: maxTokens))
                                    .frame(maxWidth: .infinity).frame(height: 13)
                                    .help("\(day.date.formatted(date: .abbreviated, time: .omitted)): \(formatTokenCount(day.usage.totalTokens)) tokens")
                                    .onTapGesture { model.selectedHeatmapDate = day.date }
                            } else { Color.clear.frame(maxWidth: .infinity).frame(height: 13) }
                        }
                    }
                }
            }
            HStack { Text("Busiest: \(days.max(by: { $0.usage.totalTokens < $1.usage.totalTokens }).flatMap { $0.usage.totalTokens > 0 ? $0.date.formatted(date: .abbreviated, time: .omitted) : nil } ?? "—")").font(.system(size: 10)).foregroundStyle(secondary); Spacer(); if let selected = model.selectedHeatmapDate, let day = days.first(where: { Calendar.current.isDate($0.date, inSameDayAs: selected) }) { Text("\(selected.formatted(date: .abbreviated, time: .omitted)) · \(formatTokenCount(day.usage.totalTokens)) tokens · cost unavailable").font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary) } }
        }.padding(15).background(panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
    }

    private func heatColor(_ tokens: Int, maximum: Int) -> Color {
        guard tokens > 0 else { return rule.opacity(0.75) }
        return green.opacity(0.2 + 0.8 * min(1, Double(tokens) / Double(maximum)))
    }

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { sectionHeading("Usage trend", trailing: model.costTrend ? "DAILY ESTIMATED COST" : "DAILY TOKENS"); Spacer(); Picker("Metric", selection: $model.costTrend) { Text("Tokens").tag(false); Text("Cost").tag(true) }.pickerStyle(.segmented).frame(width: 130) }
            Chart(model.trendDays) { day in
                AreaMark(x: .value("Date", day.date), y: .value("Usage", model.costTrend ? (day.cost ?? 0) : Double(day.usage.totalTokens))).foregroundStyle((model.costTrend ? amber : green).opacity(0.16))
                LineMark(x: .value("Date", day.date), y: .value("Usage", model.costTrend ? (day.cost ?? 0) : Double(day.usage.totalTokens))).foregroundStyle(model.costTrend ? amber : green).lineStyle(StrokeStyle(lineWidth: 2))
            }.chartXAxis { AxisMarks(values: .automatic(desiredCount: 6)) { AxisValueLabel().foregroundStyle(secondary) } }.chartYAxis { AxisMarks(position: .leading) }.frame(height: 145)
            if model.costTrend { Text("Estimated cost is unavailable without configured model pricing.").font(.system(size: 10)).foregroundStyle(secondary) }
        }.padding(15).background(panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
    }

    private func groupsSection(_ title: String, groups: [UsageGroup], empty: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading(title, trailing: "\(groups.count) GROUPS")
            if groups.isEmpty { Text(empty).font(.system(size: 10)).foregroundStyle(secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8) }
            ForEach(groups.prefix(8)) { group in
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text(group.name).font(.system(size: 11, weight: .medium)).lineLimit(1); Spacer(); Text("\(formatTokenCount(group.usage.totalTokens)) · \(Int(group.percentage.rounded()))%").font(.system(size: 9, design: .monospaced)).foregroundStyle(secondary) }
                    Text(group.provider.isEmpty ? "Estimated cost unavailable" : "\(group.provider) · estimated cost unavailable").font(.system(size: 9)).foregroundStyle(secondary)
                    GeometryReader { geometry in ZStack(alignment: .leading) { Capsule().fill(rule); Capsule().fill(blue).frame(width: max(3, geometry.size.width * group.percentage / 100)) } }.frame(height: 4)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .topLeading).padding(15).background(panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
    }

    private func usageBreakdown(_ title: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(secondary)
            Text(formatTokenCount(value)).font(.system(size: 15, weight: .medium, design: .monospaced)).foregroundStyle(.white)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14)
    }

    private func coverageRow(name: String, detail: String, state: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: name == "Codex" ? "chevron.left.forwardslash.chevron.right" : "terminal")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(amber).frame(width: 28, height: 28).background(amber.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 3) { Text(name).font(.system(size: 12, weight: .medium)); Text(detail).font(.system(size: 10)).foregroundStyle(secondary) }
            Spacer()
            Text(state).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(tint)
        }.padding(.vertical, 4)
    }

    private func pageHeader(_ title: String, detail: String) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(-0.6)
                Text(detail).font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1.2).foregroundStyle(secondary)
            }
            Spacer()
            scanButton
        }
    }

    private var scanButton: some View {
        Button { Task { await model.refresh() } } label: {
            HStack(spacing: 7) {
                Image(systemName: model.isScanning ? "arrow.triangle.2.circlepath" : "arrow.clockwise")
                Text("Scan now")
            }
            .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.white.opacity(0.84))
            .padding(.horizontal, 11).frame(height: 32).background(panel, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(rule, lineWidth: 1))
        }
        .buttonStyle(.plain).disabled(model.isScanning).help("Refresh process and usage data")
    }

    private func sectionHeading(_ title: String, trailing: String) -> some View {
        HStack { Text(title).font(.system(size: 14, weight: .semibold)); Spacer(); Text(trailing).font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(0.7).foregroundStyle(secondary) }
    }

    private func emptyPage(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 7) { Text(title).font(.system(size: 14, weight: .medium)); Text(detail).font(.system(size: 11)).foregroundStyle(secondary) }
            .frame(maxWidth: .infinity, alignment: .leading).padding(20).background(panel.opacity(0.6), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
    }

    private func noticeView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(amber); Text(text).font(.system(size: 11)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true) }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(amber.opacity(0.07))
    }

    private func columnTitle(_ title: String, width: CGFloat) -> some View {
        Text(title).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(secondary).frame(width: width, alignment: .leading)
    }

    private func symbol(for section: DashboardModel.Section) -> String {
        switch section {
        case .overview: "waveform.path.ecg"
        case .sessions: "list.bullet.rectangle.portrait"
        case .usage: "number"
        }
    }
}
