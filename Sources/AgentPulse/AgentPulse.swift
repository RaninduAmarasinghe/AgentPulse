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
        MenuBarExtra {
            MenuBarView(model: model)
        } label: {
            // Keep the status item optically square, even when the menu bar
            // changes its vertical metrics between display modes.
            Image(systemName: "waveform.path.ecg")
                .imageScale(.medium)
                .frame(width: 18, height: 18)
                .accessibilityLabel("AgentPulse")
        }
        .menuBarExtraStyle(.window)

        Window("AgentPulse", id: "dashboard") {
            DashboardView(model: model)
                .frame(minWidth: 660, minHeight: 500)
        }
        .defaultSize(width: 1080, height: 760)
    }
}
