import AppKit
import SwiftUI

@main
struct AgentPulseApp: App {
    @StateObject private var model: DashboardModel

    init() {
        let model = DashboardModel()
        _model = StateObject(wrappedValue: model)
        model.start()
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra("AgentPulse", systemImage: "waveform.path.ecg") {
            MenuBarView(model: model)
        }
        .menuBarExtraStyle(.window)

        WindowGroup("AgentPulse", id: "dashboard") {
            DashboardView(model: model)
                .frame(minWidth: 820, minHeight: 580)
        }
        .defaultSize(width: 980, height: 680)
    }
}
