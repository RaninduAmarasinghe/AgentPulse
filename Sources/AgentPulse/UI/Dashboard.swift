import SwiftUI
import Charts
import AppKit

enum DashboardAppearance: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"
    var id: String { rawValue }
    var colorScheme: ColorScheme? { self == .system ? nil : (self == .light ? .light : .dark) }
}

struct DashboardView: View {
    @ObservedObject var model: DashboardModel

    private let background = Color(nsColor: .windowBackgroundColor)
    private let panel = Color(nsColor: .controlBackgroundColor)
    private let rule = Color.primary.opacity(0.10)
    private let secondary = Color.secondary
    private let amber = Color(nsColor: .systemOrange)
    private let green = Color(nsColor: .systemGreen)
    private let blue = Color(nsColor: .systemBlue)

    var body: some View {
        mainContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background)
            .foregroundStyle(.primary)
            .preferredColorScheme(model.appearance.colorScheme)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Section", selection: $model.selectedSection) {
                        ForEach(DashboardModel.Section.allCases) { section in
                            Label(section.rawValue, systemImage: symbol(for: section)).tag(section)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
                ToolbarItem(placement: .primaryAction) {
                    scanToolbarButton
                }
            }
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
        case .updates: updatesPage
        case .settings: settingsPage
        }
    }

    private var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                overviewHeader
                metrics.padding(.top, 20)
                usageOverview.padding(.top, 16)
                if let notice = model.persistenceNotice { noticeView(notice).padding(.top, 18) }
                if let error = model.scanError { noticeView("Process scan failed: \(error)").padding(.top, 10) }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var usageOverview: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionHeading("Usage", trailing: "LOCAL CODEX + CLAUDE EVENTS")
                Picker("Date range", selection: $model.usageRange) {
                    ForEach(UsageDateRange.allCases) { Text($0.title).tag($0) }
                }.labelsHidden().frame(width: 126)
            }
            HStack(spacing: 8) {
                Picker("Provider", selection: $model.providerFilter) {
                    ForEach(model.availableProviders, id: \.self) { Text($0 == "All providers" ? $0 : $0.capitalized).tag($0) }
                }.labelsHidden().frame(width: 130)
                Picker("Model", selection: $model.modelFilter) {
                    ForEach(model.availableModels, id: \.self) { Text($0).tag($0) }
                }.labelsHidden().frame(maxWidth: 220)
            }
            if model.usageRange == .custom {
                HStack { DatePicker("From", selection: $model.customStart, displayedComponents: .date); DatePicker("Through", selection: $model.customEnd, displayedComponents: .date) }.font(.system(size: 11))
            }
            ViewThatFits(in: .horizontal) {
              HStack(spacing: 12) {
                usageCard("Agent usage", trailing: "CODEX + CLAUDE", tokenTotal: model.selectedUsage.totalTokens) {
                    usageBreakdowns
                }
                usageCard("Spending", trailing: "ESTIMATE", tokenTotal: nil) {
                    spendingSummary
                }
              }
              VStack(spacing: 12) {
                usageCard("Agent usage", trailing: "CODEX + CLAUDE", tokenTotal: model.selectedUsage.totalTokens) { usageBreakdowns }
                usageCard("Spending", trailing: "ESTIMATE", tokenTotal: nil) {
                    spendingSummary
                }
              }
            }
            modelCostBreakdown
            heatmapSection
            trendSection
            ViewThatFits(in: .horizontal) {
              HStack(alignment: .top, spacing: 12) {
                groupsSection("Models", groups: model.analytics.models(model.selectedUsageEvents), empty: "Model identifiers are not recorded for these events.")
                groupsSection("Projects", groups: model.analytics.projects(model.selectedUsageEvents), empty: "No usage records in this range.")
              }
              VStack(spacing: 12) {
                groupsSection("Models", groups: model.analytics.models(model.selectedUsageEvents), empty: "Model identifiers are not recorded for these events.")
                groupsSection("Projects", groups: model.analytics.projects(model.selectedUsageEvents), empty: "No usage records in this range.")
              }
            }
            sourceCoverage
        }
    }

    private var modelCostBreakdown: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeading("Model cost breakdown", trailing: "PER MODEL · USD API ESTIMATE")
            if !model.providerCostTotals.isEmpty {
                HStack(spacing: 18) {
                    ForEach(model.providerCostTotals, id: \.provider) { item in
                        Text("\(item.provider == "openai" ? "OpenAI" : item.provider == "anthropic" ? "Anthropic" : item.provider)  \(formatEstimatedCost(item.cost))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(amber)
                    }
                }
            }
            HStack {
                Text("Provider / agent / model"); Spacer(); Text("INPUT"); Text("OUTPUT"); Text("COST")
            }.font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(secondary)
            ForEach(model.modelCostGroups) { group in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(group.providerID == "openai" ? "OpenAI" : group.providerID == "anthropic" ? "Anthropic" : group.providerID) · \(group.codingAgent) · \(group.modelID)")
                            .font(.system(size: 10, weight: .medium)).lineLimit(1)
                        if !group.isSupported {
                            Text(group.isModelKnown ? "Usage pricing unavailable" : "Unknown model · cost unavailable")
                                .font(.system(size: 9)).foregroundStyle(.orange)
                        }
                    }
                    Spacer(minLength: 6)
                    Text(formatTokenCount(group.usage.inputTokens)).frame(width: 84, alignment: .trailing)
                    Text(formatTokenCount(group.usage.outputTokens)).frame(width: 72, alignment: .trailing)
                    Text(group.estimatedCost.map(formatEstimatedCost) ?? "—").frame(width: 76, alignment: .trailing)
                }.font(.system(size: 9, design: .monospaced))
                Rectangle().fill(rule).frame(height: 1)
            }
            if model.modelCostGroups.isEmpty { Text("No model usage in this date range.").font(.system(size: 10)).foregroundStyle(secondary) }
        }.padding(14).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var usageBreakdowns: some View {
        HStack(spacing: 0) {
            usageBreakdown("INPUT", value: model.selectedUsage.inputTokens)
            usageBreakdown("CACHED", value: model.selectedUsage.cachedInputTokens)
            usageBreakdown("CACHE WRITE", value: model.selectedUsage.cacheCreationInputTokens)
            usageBreakdown("OUTPUT", value: model.selectedUsage.outputTokens)
            usageBreakdown("REASONING", value: model.selectedUsage.reasoningOutputTokens)
        }
    }

    @ViewBuilder private var spendingSummary: some View {
        if let estimate = model.selectedCostEstimate {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(estimate.isComplete ? "" : "Partial · ")\(formatEstimatedCost(estimate.pricedCost))")
                    .font(.system(size: 23, weight: .medium, design: .monospaced)).foregroundStyle(amber)
                Text(estimate.isComplete ? "API-equivalent estimate from model rates." : "Unpriced models: \(estimate.unknownModels.joined(separator: ", "))")
                    .font(.system(size: 10)).foregroundStyle(secondary)
            }
        }
    }

    private var sourceCoverage: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeading("Data sources", trailing: "ON THIS MAC")
            coverageRow(name: "Codex", detail: "Dated token deltas from local rollout logs", state: model.codexLogCount > 0 ? "READING" : "NO LOGS", tint: model.codexLogCount > 0 ? green : secondary)
            Rectangle().fill(rule).frame(height: 1)
            coverageRow(name: "Claude Code", detail: "Usage metadata from local session JSONL", state: model.claudeLogCount > 0 ? "READING" : "NO LOGS", tint: model.claudeLogCount > 0 ? green : secondary)
        }.padding(15).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var updatesPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader("Updates", detail: "AGENTPULSE RELEASES")
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionHeading("Installed version", trailing: "CURRENT BUILD")
                            Text("Version \(model.installedVersion)").font(.system(size: 17, weight: .semibold, design: .rounded))
                            if model.isCheckingForUpdates {
                                Label("Checking GitHub Releases…", systemImage: "arrow.triangle.2.circlepath").font(.system(size: 11)).foregroundStyle(secondary)
                            } else if let error = model.updateCheckError {
                                Label(error, systemImage: "exclamationmark.circle").font(.system(size: 11)).foregroundStyle(amber)
                            } else if let release = model.latestRelease {
                                if model.updateAvailable {
                                    Label("Version \(release.tagName) is available", systemImage: "arrow.down.circle.fill").font(.system(size: 12, weight: .medium)).foregroundStyle(green)
                                } else {
                                    Label("You’re up to date · \(release.tagName)", systemImage: "checkmark.circle.fill").font(.system(size: 11)).foregroundStyle(green)
                                }
                            } else {
                                Text("Check GitHub for the latest AgentPulse release.").font(.system(size: 11)).foregroundStyle(secondary)
                            }
                            if let checked = model.updateCheckDate {
                                Text("Last checked \(checked.formatted(date: .omitted, time: .shortened))").font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 8) {
                            Button {
                                Task { await model.checkForUpdates() }
                            } label: {
                                Label("Check for Updates", systemImage: "arrow.clockwise")
                            }
                            .disabled(model.isCheckingForUpdates)
                            .buttonStyle(.bordered).controlSize(.small)
                            if model.updateAvailable, let release = model.latestRelease {
                                Button("View Update") {
                                    NSWorkspace.shared.open(release.htmlURL)
                                }
                                .buttonStyle(.borderedProminent).controlSize(.small)
                            }
                        }
                    }
                    Text("Update checks run automatically once a day. Release notes and downloads open on GitHub.").font(.system(size: 10)).foregroundStyle(secondary)
                }.padding(16).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }.padding(28).frame(maxWidth: 900, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var settingsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader("Settings", detail: "PERSONALIZE AGENTPULSE")
                VStack(alignment: .leading, spacing: 14) {
                    sectionHeading("Appearance", trailing: "WINDOW THEME")
                    Picker("Appearance", selection: $model.appearance) {
                        ForEach(DashboardAppearance.allCases) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented).frame(maxWidth: 360)
                    Text("System follows your macOS appearance setting.").font(.system(size: 11)).foregroundStyle(secondary)
                }.padding(16).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }.padding(28).frame(maxWidth: 900, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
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
        }
    }

    private var metrics: some View {
        HStack(spacing: 0) {
            metric("ACTIVE SESSIONS", value: String(model.activeAgentCount), note: "logical sessions", tint: model.activeAgentCount > 0 ? green : .white)
            metric(
                "TOKENS TODAY",
                value: model.usageToday.map { formatTokenCount($0.totalTokens) } ?? "—",
                note: model.usageToday == nil ? "dated usage unavailable" : "Codex + Claude Code events",
                tint: amber
            )
            metric(
                "ESTIMATED COST",
                value: model.todayCostEstimate.map { formatEstimatedCost($0.pricedCost) } ?? "—",
                note: model.todayCostEstimate.map { $0.isComplete ? "automatic API estimate" : "partial · unknown: \($0.unknownModels.joined(separator: ", "))" } ?? "no usage today",
                tint: model.todayCostEstimate == nil ? .white : amber
            )
        }
        .padding(.vertical, 16).background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                    ScrollView(.horizontal) {
                      VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            HStack {
                                columnTitle("AGENT", width: 170); columnTitle("STARTED", width: 190)
                                columnTitle("DURATION", width: 120); Spacer(minLength: 80)
                            }.padding(.horizontal, 14).padding(.vertical, 11).background(panel)
                            ForEach(model.sessionDisplayModels) { session in
                            HStack {
                                HStack(spacing: 8) { Circle().fill(session.isActive ? green : secondary.opacity(0.6)).frame(width: 6, height: 6); Text(session.agentName).font(.system(size: 12, weight: .medium)) }.frame(width: 170, alignment: .leading)
                                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened)).frame(width: 190, alignment: .leading)
                                Text(session.durationLabel).foregroundStyle(amber).frame(width: 120, alignment: .leading)
                                Spacer(minLength: 80)
                                Text(session.isActive ? "ACTIVE" : "ENDED").font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(session.isActive ? green : secondary)
                            }
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(.primary.opacity(0.82)).padding(.horizontal, 14).frame(height: 48)
                            Rectangle().fill(rule).frame(height: 1)
                            }
                        }
                      }
                      .frame(minWidth: 600, alignment: .leading)
                    }.scrollIndicators(.automatic)
                }
            }
            .padding(28).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var usagePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Usage analytics").font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(-0.6)
                        Text("REAL TOKEN EVENTS · LOCAL CODEX + CLAUDE LOGS").font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1).foregroundStyle(secondary)
                    }
                    Spacer()
                    Picker("Date range", selection: $model.usageRange) {
                        ForEach(UsageDateRange.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().frame(width: 130)
                }
                if model.usageRange == .custom {
                    HStack { DatePicker("From", selection: $model.customStart, displayedComponents: .date); DatePicker("Through", selection: $model.customEnd, displayedComponents: .date) }.font(.system(size: 11))
                }
                HStack(spacing: 8) {
                    Picker("Provider", selection: $model.providerFilter) {
                        ForEach(model.availableProviders, id: \.self) { Text($0 == "All providers" ? $0 : $0.capitalized).tag($0) }
                    }.labelsHidden().frame(width: 130)
                    Picker("Model", selection: $model.modelFilter) {
                        ForEach(model.availableModels, id: \.self) { Text($0).tag($0) }
                    }.labelsHidden().frame(maxWidth: 220)
                }
                HStack(spacing: 12) {
                    usageCard("Agent usage", trailing: "CODEX + CLAUDE · LOCAL", tokenTotal: model.selectedUsage.totalTokens) {
                        HStack(spacing: 0) {
                            usageBreakdown("INPUT", value: model.selectedUsage.inputTokens)
                            usageBreakdown("CACHED", value: model.selectedUsage.cachedInputTokens)
                            usageBreakdown("CACHE WRITE", value: model.selectedUsage.cacheCreationInputTokens)
                            usageBreakdown("OUTPUT", value: model.selectedUsage.outputTokens)
                            usageBreakdown("REASONING", value: model.selectedUsage.reasoningOutputTokens)
                        }
                    }
                    usageCard("Spending", trailing: "ESTIMATES", tokenTotal: nil) {
                        VStack(alignment: .leading, spacing: 7) {
                            spendingSummary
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
                modelCostBreakdown
                VStack(alignment: .leading, spacing: 10) {
                    sectionHeading("Source coverage", trailing: "LOCAL DATA")
                    coverageRow(name: "Codex", detail: "Dated token deltas from rollout JSONL", state: model.codexLogCount > 0 ? "READING" : "NO LOGS", tint: model.codexLogCount > 0 ? green : secondary)
                    Rectangle().fill(rule).frame(height: 1)
                    coverageRow(name: "Claude Code", detail: "Assistant usage metadata from local session JSONL", state: model.claudeLogCount > 0 ? "READING" : "NO LOGS", tint: model.claudeLogCount > 0 ? green : secondary)
                    Rectangle().fill(rule).frame(height: 1)
                    sectionHeading("Now", trailing: "PROCESS SESSION STATUS")
                    if model.activeSessionDisplayModels.isEmpty {
                        Text("No agent sessions are currently detected.").font(.system(size: 11)).foregroundStyle(secondary).padding(.top, 2)
                    } else {
                        ForEach(model.activeSessionDisplayModels) { session in
                            HStack { Circle().fill(green).frame(width: 6, height: 6); Text(session.agentName).font(.system(size: 11, weight: .medium)); Text("Running · \(session.durationLabel)").font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary); Spacer(); Text("model · project · tokens unavailable").font(.system(size: 9)).foregroundStyle(secondary) }
                        }
                    }
                }.padding(15).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(28).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func usageCard<Content: View>(_ title: String, trailing: String, tokenTotal: Int?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack { Text(title).font(.system(size: 13, weight: .semibold)); Spacer(); Text(trailing).font(.system(size: 8, weight: .medium, design: .monospaced)).tracking(0.7).foregroundStyle(secondary) }
            if let tokenTotal { Text(formatTokenCount(tokenTotal)).font(.system(size: 27, weight: .medium, design: .monospaced)).foregroundStyle(amber) }
            content()
        }.frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading).padding(15).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
            HStack { Text("Busiest: \(days.max(by: { $0.usage.totalTokens < $1.usage.totalTokens }).flatMap { $0.usage.totalTokens > 0 ? $0.date.formatted(date: .abbreviated, time: .omitted) : nil } ?? "—")").font(.system(size: 10)).foregroundStyle(secondary); Spacer(); if let selected = model.selectedHeatmapDate, let day = days.first(where: { Calendar.current.isDate($0.date, inSameDayAs: selected) }) { Text("\(selected.formatted(date: .abbreviated, time: .omitted)) · \(formatTokenCount(day.usage.totalTokens)) tokens\(day.cost.map { " · \(formatEstimatedCost($0))" } ?? "")").font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary) } }
        }.padding(15).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func heatColor(_ tokens: Int, maximum: Int) -> Color {
        guard tokens > 0 else { return rule.opacity(0.75) }
        return green.opacity(0.2 + 0.8 * min(1, Double(tokens) / Double(maximum)))
    }

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 12) {
                    trendTitle
                    Spacer(minLength: 8)
                    metricPicker
                }
                VStack(alignment: .leading, spacing: 10) {
                    trendTitle
                    HStack {
                        Spacer(minLength: 0)
                        metricPicker
                    }
                }
            }
            Chart(model.trendDays) { day in
                AreaMark(x: .value("Date", day.date), y: .value("Usage", model.costTrend ? (day.cost ?? 0) : Double(day.usage.totalTokens))).foregroundStyle((model.costTrend ? amber : green).opacity(0.16))
                LineMark(x: .value("Date", day.date), y: .value("Usage", model.costTrend ? (day.cost ?? 0) : Double(day.usage.totalTokens))).foregroundStyle(model.costTrend ? amber : green).lineStyle(StrokeStyle(lineWidth: 2))
            }.chartXAxis { AxisMarks(values: .automatic(desiredCount: 6)) { AxisValueLabel().foregroundStyle(secondary) } }.chartYAxis { AxisMarks(position: .leading) }.frame(height: 145)
            if model.costTrend && model.selectedEstimatedCost == nil { Text("Cost is unavailable until each model in this range has a configured rate.").font(.system(size: 10)).foregroundStyle(secondary) }
        }.padding(15).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var trendTitle: some View {
        HStack(spacing: 8) {
            Text("Usage trend").font(.system(size: 14, weight: .semibold)).fixedSize(horizontal: true, vertical: false)
            Text(model.costTrend ? "DAILY ESTIMATED COST" : "DAILY TOKENS")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(secondary)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var metricPicker: some View {
        Picker("Metric", selection: $model.costTrend) {
            Text("Tokens").tag(false)
            Text("Cost").tag(true)
        }
        .pickerStyle(.segmented)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func groupsSection(_ title: String, groups: [UsageGroup], empty: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading(title, trailing: "\(groups.count) GROUPS")
            if groups.isEmpty { Text(empty).font(.system(size: 10)).foregroundStyle(secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8) }
            ForEach(groups.prefix(8)) { group in
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text(group.name).font(.system(size: 11, weight: .medium)).lineLimit(1); Spacer(); Text("\(formatTokenCount(group.usage.totalTokens)) · \(Int(group.percentage.rounded()))%").font(.system(size: 9, design: .monospaced)).foregroundStyle(secondary) }
                    Text(group.cost.map { "\(group.provider.isEmpty ? "" : "\(group.provider) · ")\(formatEstimatedCost($0)) estimated" } ?? (group.provider.isEmpty ? "Estimated cost unavailable" : "\(group.provider) · estimated cost unavailable")).font(.system(size: 9)).foregroundStyle(secondary)
                    GeometryReader { geometry in ZStack(alignment: .leading) { Capsule().fill(rule); Capsule().fill(blue).frame(width: max(3, geometry.size.width * group.percentage / 100)) } }.frame(height: 4)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .topLeading).padding(15).background(.quaternary.opacity(0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func usageBreakdown(_ title: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(secondary).lineLimit(1).minimumScaleFactor(0.8)
            Text(formatTokenCount(value)).font(.system(size: 15, weight: .medium, design: .monospaced)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.65)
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
                HStack(spacing: 10) {
                    Text(title).font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(-0.6)
                }
                Text(detail).font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1.2).foregroundStyle(secondary)
            }
            Spacer()
        }
    }

    private var scanToolbarButton: some View {
        Button { Task { await model.refresh() } } label: {
            Label(model.isScanning ? "Updating" : "Scan now", systemImage: "arrow.clockwise")
        }
        .disabled(model.isScanning).help("Refresh process and usage data")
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
        case .updates: "arrow.down.circle"
        case .settings: "gearshape"
        }
    }
}
