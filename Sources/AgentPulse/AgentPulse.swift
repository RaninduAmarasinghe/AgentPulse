
import Foundation

@main
struct AgentPulseApp {

    static func main() async {

        print("""
        
        ==================================
                  AGENT PULSE
           AI Agent Activity Monitor
        ==================================
        
        """)

        let monitor = AgentMonitor()

        await monitor.start()

        print("\nMonitoring active. Press Control + C to exit.\n")

        while !Task.isCancelled {

            do {
                try await Task.sleep(
                    nanoseconds: 60_000_000_000
                )
            } catch {
                break
            }
        }

        await monitor.stop()
    }
}
