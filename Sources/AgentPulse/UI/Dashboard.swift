import SwiftUI

struct DashboardView: View {
    @ObservedObject var model: DashboardModel

    private let background = Color(red: 0.055, green: 0.067, blue: 0.078)
    private let panel = Color(red: 0.085, green: 0.101, blue: 0.117)
    private let rule = Color(red: 0.17, green: 0.20, blue: 0.22)
    private let secondary = Color(red: 0.58, green: 0.64, blue: 0.67)
    private let amber = Color(red: 0.95, green: 0.66, blue: 0.31)
    private let green = Color(red: 0.40, green: 0.83, blue: 0.61)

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
                pageHeader("Activity recorder", detail: "LOCAL PROCESS SIGNAL · LIVE")
                metrics.padding(.top, 30)
                liveSection.padding(.top, 34)
                recentSection.padding(.top, 34)
                if let notice = model.persistenceNotice { noticeView(notice).padding(.top, 18) }
                if let error = model.scanError { noticeView("Process scan failed: \(error)").padding(.top, 10) }
            }
            .padding(.horizontal, 38).padding(.top, 32).padding(.bottom, 32)
            .frame(maxWidth: 1100, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var metrics: some View {
        HStack(spacing: 0) {
            metric("ACTIVE AGENTS", value: String(format: "%02d", model.activeAgentCount), note: "observed now", tint: model.activeAgentCount > 0 ? green : .white)
            metric("TIME TODAY", value: formatDuration(model.todayDuration), note: "tracked locally", tint: .white)
            metric("CODEX LOGS", value: formatTokenCount(model.codexLogCount), note: "local session files", tint: .white)
            metric("TOKENS LOGGED", value: formatTokenCount(model.codexUsage.totalTokens), note: "Codex cumulative", tint: amber)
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
        .overlay(alignment: .leading) { if title != "ACTIVE AGENTS" { Rectangle().fill(rule).frame(width: 1).padding(.vertical, 3) } }
    }

    private var liveSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("Live signal", trailing: model.isScanning ? "SCANNING" : "2 SEC INTERVAL")
            if model.activeSessions.isEmpty {
                HStack(spacing: 14) {
                    Image(systemName: "waveform.path").font(.system(size: 20, weight: .light)).foregroundStyle(secondary).frame(width: 42, height: 42).background(panel)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.lastScanAt == nil ? "Listening for agent processes" : "No active agent processes").font(.system(size: 13, weight: .medium))
                        Text("Codex and Claude Code activity appears here when detected.").font(.system(size: 11)).foregroundStyle(secondary)
                    }
                    Spacer()
                    Button { Task { await model.refresh() } } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .medium)).foregroundStyle(secondary).padding(9).background(panel, in: RoundedRectangle(cornerRadius: 6))
                    }.buttonStyle(.plain).help("Scan now")
                }
                .padding(16).background(panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))
            } else {
                VStack(spacing: 0) {
                    ForEach(model.activeSessions) { session in
                        SessionRow(session: session, active: true, amber: amber, green: green, secondary: secondary)
                        if session.id != model.activeSessions.last?.id { Rectangle().fill(rule).frame(height: 1).padding(.leading, 48) }
                    }
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("Recent recordings", trailing: "\(model.completedSessions.count) SESSIONS")
            if model.completedSessions.isEmpty {
                Text("Completed sessions will be added to the local log.").font(.system(size: 11)).foregroundStyle(secondary).padding(.vertical, 9)
            } else {
                VStack(spacing: 0) {
                    ForEach(model.completedSessions.prefix(5)) { session in
                        SessionRow(session: session, active: false, amber: amber, green: green, secondary: secondary)
                        if session.id != model.completedSessions.prefix(5).last?.id { Rectangle().fill(rule).frame(height: 1).padding(.leading, 48) }
                    }
                }
            }
        }
    }

    private var sessionsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader("Session log", detail: "PROCESS IDENTITY · START · DURATION")
                if model.sessions.isEmpty {
                    emptyPage("No sessions recorded yet", detail: "Detected agent sessions are saved locally as they start and end.")
                } else {
                    VStack(spacing: 0) {
                        HStack {
                            columnTitle("AGENT", width: 170); columnTitle("STARTED", width: 170)
                            columnTitle("DURATION", width: 120); columnTitle("PROCESS", width: 90); Spacer()
                        }.padding(.horizontal, 14).padding(.vertical, 11).background(panel)
                        ForEach(model.sessions.sorted { $0.startedAt > $1.startedAt }) { session in
                            HStack {
                                HStack(spacing: 8) { Circle().fill(session.isActive ? green : secondary.opacity(0.6)).frame(width: 6, height: 6); Text(session.agentType.rawValue).font(.system(size: 12, weight: .medium)) }.frame(width: 170, alignment: .leading)
                                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened)).frame(width: 170, alignment: .leading)
                                Text(formatDuration(session.duration)).foregroundStyle(amber).frame(width: 120, alignment: .leading)
                                Text("PID \(session.processIdentity.pid)").frame(width: 90, alignment: .leading)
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
            VStack(alignment: .leading, spacing: 24) {
                pageHeader("Usage recorder", detail: "LOCAL CODEX SESSION METADATA")
                HStack(alignment: .firstTextBaseline, spacing: 13) {
                    Text(formatTokenCount(model.codexUsage.totalTokens)).font(.system(size: 42, weight: .medium, design: .monospaced)).tracking(-1.5).foregroundStyle(amber).contentTransition(.numericText())
                    Text("tokens in \(model.codexLogCount) local log files").font(.system(size: 12)).foregroundStyle(secondary)
                }
                HStack(spacing: 0) {
                    usageBreakdown("INPUT", value: model.codexUsage.inputTokens)
                    usageBreakdown("CACHED INPUT", value: model.codexUsage.cachedInputTokens)
                    usageBreakdown("OUTPUT", value: model.codexUsage.outputTokens)
                    usageBreakdown("REASONING", value: model.codexUsage.reasoningOutputTokens)
                }
                .padding(.vertical, 17).background(panel.opacity(0.55))
                .overlay(alignment: .top) { Rectangle().fill(rule).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                VStack(alignment: .leading, spacing: 11) {
                    sectionHeading("Source coverage", trailing: "LOCAL ONLY")
                    coverageRow(name: "Codex", detail: "Token counts read from rollout JSONL metadata", state: model.codexLogCount > 0 ? "READING" : "NO LOGS", tint: model.codexLogCount > 0 ? green : secondary)
                    Rectangle().fill(rule).frame(height: 1)
                    coverageRow(name: "Claude Code", detail: "Process activity and session time are available", state: "ACTIVITY", tint: green)
                }
                .padding(16).background(panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(rule, lineWidth: 1))

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "info.circle").foregroundStyle(amber)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Cost estimates are not enabled").font(.system(size: 12, weight: .semibold))
                        Text("A trustworthy estimate needs the model and verified current rates. AgentPulse does not infer either from token totals.")
                            .font(.system(size: 11)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(15).frame(maxWidth: .infinity, alignment: .leading).background(amber.opacity(0.07), in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(amber.opacity(0.25), lineWidth: 1))
            }
            .padding(.horizontal, 38).padding(.top, 32).frame(maxWidth: 1100, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
        }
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
            Button { Task { await model.refresh() } } label: {
                HStack(spacing: 7) { Image(systemName: model.isScanning ? "arrow.triangle.2.circlepath" : "arrow.clockwise"); Text("Scan now") }
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.white.opacity(0.84)).padding(.horizontal, 11).frame(height: 32).background(panel, in: RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).stroke(rule, lineWidth: 1))
            }.buttonStyle(.plain).disabled(model.isScanning).help("Refresh process and usage data")
        }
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

private struct SessionRow: View {
    let session: AgentSession
    let active: Bool
    let amber: Color
    let green: Color
    let secondary: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.agentType == .codex ? "chevron.left.forwardslash.chevron.right" : "terminal")
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(active ? green : amber).frame(width: 34, height: 34)
                .background((active ? green : amber).opacity(0.1), in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(session.agentType.rawValue).font(.system(size: 12, weight: .semibold))
                    if active { Circle().fill(green).frame(width: 5, height: 5); Text("ACTIVE").font(.system(size: 8, weight: .semibold, design: .monospaced)).tracking(0.6).foregroundStyle(green) }
                }
                Text("PID \(session.processIdentity.pid)  ·  \(session.startedAt.formatted(date: .omitted, time: .shortened))").font(.system(size: 10, design: .monospaced)).foregroundStyle(secondary)
            }
            Spacer()
            Text(formatDuration(session.duration)).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(active ? amber : Color.white.opacity(0.85)).monospacedDigit()
        }
        .padding(.horizontal, 14).frame(height: 60).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
