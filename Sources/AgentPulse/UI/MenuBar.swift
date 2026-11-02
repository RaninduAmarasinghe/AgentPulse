import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.openWindow) private var openWindow

    private let amber = Color(red: 0.95, green: 0.66, blue: 0.31)
    private let green = Color(red: 0.40, green: 0.83, blue: 0.61)
    private let secondary = Color(red: 0.58, green: 0.64, blue: 0.67)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("AgentPulse").font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text(model.activeAgentCount == 0 ? "NO ACTIVE SIGNAL" : "\(model.activeAgentCount) AGENT\(model.activeAgentCount == 1 ? "" : "S") DETECTED")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.8).foregroundStyle(model.activeAgentCount == 0 ? secondary : green)
                }
                Spacer()
                Image(systemName: "waveform.path.ecg").font(.system(size: 19, weight: .medium)).foregroundStyle(amber)
            }
            .padding(.bottom, 12)

            SignalTrace(active: model.activeAgentCount > 0, color: model.activeAgentCount > 0 ? green : secondary.opacity(0.65))
                .frame(height: 34)
                .padding(.bottom, 13)

            Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

            if model.activeSessions.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "ear").font(.system(size: 14)).foregroundStyle(secondary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.lastScanAt == nil ? "Starting monitor" : "Standing by")
                            .font(.system(size: 12, weight: .medium))
                        Text("Codex and Claude Code are checked locally.")
                            .font(.system(size: 10)).foregroundStyle(secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 18)
            } else {
                VStack(spacing: 0) {
                    ForEach(model.activeSessions) { session in
                        HStack(spacing: 9) {
                            Circle().fill(green).frame(width: 6, height: 6)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.agentType.rawValue).font(.system(size: 12, weight: .medium))
                                Text("PID \(session.processIdentity.pid)").font(.system(size: 9, design: .monospaced)).foregroundStyle(secondary)
                            }
                            Spacer()
                            Text(formatDuration(session.duration)).font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(amber)
                        }
                        .padding(.vertical, 10)
                        if session.id != model.activeSessions.last?.id {
                            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
                        }
                    }
                }
                .padding(.vertical, 3)
            }

            HStack(spacing: 14) {
                stat("TODAY", value: formatDuration(model.todayDuration))
                Rectangle().fill(Color.white.opacity(0.12)).frame(width: 1, height: 26)
                stat("CODEX TOKENS", value: formatTokenCount(model.codexUsage.totalTokens))
            }
            .padding(.vertical, 11)
            .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1) }

            Button {
                openWindow(id: "dashboard")
            } label: {
                HStack {
                    Text("Open activity recorder")
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold))
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .frame(height: 33)
                .background(amber.opacity(0.17), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(amber.opacity(0.30), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .padding(.top, 10)

            HStack {
                Text("LOCAL ONLY").tracking(0.8)
                Spacer()
                if let lastScan = model.lastScanAt {
                    Text("SCAN \(lastScan.formatted(date: .omitted, time: .shortened).uppercased())")
                } else {
                    Text("INITIALIZING")
                }
            }
            .font(.system(size: 8, weight: .medium, design: .monospaced))
            .foregroundStyle(secondary.opacity(0.85))
            .padding(.top, 12)

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                HStack {
                    Text("Quit AgentPulse")
                    Spacer()
                    Text("⌘Q").font(.system(size: 9, design: .monospaced)).foregroundStyle(secondary)
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(secondary)
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 5)
        }
        .padding(16)
        .frame(width: 320)
        .background(Color(red: 0.055, green: 0.067, blue: 0.078))
        .preferredColorScheme(.dark)
        .task { model.start() }
    }

    private func stat(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 8, weight: .semibold, design: .monospaced)).tracking(0.7).foregroundStyle(secondary)
            Text(value).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
