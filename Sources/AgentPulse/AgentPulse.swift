import Foundation

@main
struct AgentPulseApp {

    static func main() {

        print(
            """

            ==================================
                      AGENT PULSE
               AI Agent Activity Monitor
            ==================================

            Scanning for AI agents...

            """)

        let detector = AgentDetector()

        let agents = detector.detectAgents()

        if agents.isEmpty {

            print("No AI agents detected.")

        } else {

            print("\nDetected AI Agents:\n")

            for agent in agents {
                print("✓ \(agent.rawValue)")
            }
        }

        print("\nScan completed.")
    }
}
