import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.openWindow) private var openWindow

    private let amber = Color(red: 0.95, green: 0.66, blue: 0.31)
    private let green = Color(red: 0.40, green: 0.83, blue: 0.61)
    private let secondary = Color(red: 0.58, green: 0.64, blue: 0.67)
    private let rule = Color.white.opacity(0.10)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            SignalTrace(
                active: model.activeAgentCount > 0,
                color: model.activeAgentCount > 0 ? green : secondary.opacity(0.65)
            )
            .frame(height: 34)
            .padding(.bottom, 13)

            Rectangle().fill(rule).frame(height: 1)
            activeSessionList
            summary
            openRecorderButton
            footer
            quitButton
        }
        .padding(16)
        .frame(width: 320)
        .background(Color(red: 0.055, green: 0.067, blue: 0.078))
        .preferredColorScheme(.dark)
        .task { model.start() }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("AgentPulse")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                Text("\(model.activeAgentCount) ACTIVE SESSION\(model.activeAgentCount == 1 ? "" : "S")")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(model.activeAgentCount == 0 ? secondary : green)
                    .accessibilityLabel("\(model.activeAgentCount) active sessions")
            }
            Spacer()
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(amber)
                .accessibilityHidden(true)
        }
        .padding(.bottom, 12)
    }

    @ViewBuilder private var activeSessionList: some View {
        let sessions = model.activeSessionDisplayModels
        if sessions.isEmpty {
            HStack(spacing: 10) {
                Image(systemName: "ear")
                    .font(.system(size: 14))
                    .foregroundStyle(secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.lastScanAt == nil ? "Starting monitor" : "Standing by")
                        .font(.system(size: 12, weight: .medium))
                    Text("Codex and Claude Code are checked locally.")
                        .font(.system(size: 10))
                        .foregroundStyle(secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 17)
        } else {
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(sessions) { session in
                        activeSessionRow(session)
                        if session.id != sessions.last?.id {
                            Rectangle().fill(rule).frame(height: 1).padding(.leading, 15)
                        }
                    }
                }
            }
            .frame(height: min(CGFloat(sessions.count) * 54, 216))
            .accessibilityLabel("Active agent sessions")
        }
    }

    private func activeSessionRow(_ session: AgentSessionDisplayModel) -> some View {
        HStack(spacing: 9) {
            Circle()
                .fill(green)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.agentName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                Text(session.statusLabel)
                    .font(.system(size: 10))
                    .foregroundStyle(secondary)
            }
            Spacer(minLength: 8)
            Text(session.durationLabel)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(amber)
                .monospacedDigit()
        }
        .padding(.horizontal, 2)
        .frame(height: 54)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var summary: some View {
        HStack(spacing: 14) {
            stat("TODAY", value: formatDuration(model.todayDuration))
            Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1, height: 26)
            stat("CODEX TOKENS", value: formatTokenCount(model.codexUsage.totalTokens))
        }
        .padding(.vertical, 11)
        .overlay(alignment: .top) { Rectangle().fill(rule).frame(height: 1) }
    }

    private var openRecorderButton: some View {
        Button {
            openWindow(id: "dashboard")
        } label: {
            HStack {
                Text("Open activity recorder")
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .frame(height: 33)
            .background(amber.opacity(0.17), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(amber.opacity(0.30), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.top, 9)
    }

    private var footer: some View {
        HStack {
            Text("LOCAL ONLY").tracking(0.8)
            Spacer()
            if let lastScan = model.lastScanAt {
                Text("LAST SCAN  \(lastScan.formatted(date: .omitted, time: .shortened).uppercased())")
            } else {
                Text("INITIALIZING")
            }
        }
        .font(.system(size: 8, weight: .medium, design: .monospaced))
        .foregroundStyle(secondary.opacity(0.85))
        .padding(.top, 11)
    }

    private var quitButton: some View {
        Button {
            NSApplication.shared.terminate(nil)
        } label: {
            HStack {
                Text("Quit AgentPulse")
                Spacer()
                Text("⌘Q")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(secondary)
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(secondary)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 5)
    }

    private func stat(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(secondary)
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.white)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
