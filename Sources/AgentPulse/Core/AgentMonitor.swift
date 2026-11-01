import Foundation

actor AgentMonitor {

    private let detector: AgentDetector

    private let pollingIntervalNanoseconds: UInt64

    private var activeAgents: Set<AgentType> = []

    private var monitoringTask: Task<Void, Never>?

    init(
        detector: AgentDetector = AgentDetector(),
        pollingIntervalNanoseconds: UInt64 = 2_000_000_000
    ) {
        self.detector = detector
        self.pollingIntervalNanoseconds = pollingIntervalNanoseconds
    }

    // MARK: - Start Monitoring

    func start() {

        guard monitoringTask == nil else {
            print("Agent monitoring is already running.")
            return
        }

        print("AgentPulse monitoring started.")

        monitoringTask = Task { [weak self] in
            await self?.monitorLoop()
        }
    }

    // MARK: - Stop Monitoring

    func stop() {

        guard let task = monitoringTask else {
            return
        }

        task.cancel()
        monitoringTask = nil

        print("AgentPulse monitoring stopped.")
    }

    // MARK: - Monitoring Loop

    private func monitorLoop() async {

        while !Task.isCancelled {

            do {
                let detectedAgents = Set(
                    try detector.detectAgents()
                )

                reportChanges(detectedAgents)

            } catch {
                print("Monitoring scan failed: \(error)")
            }

            do {
                try await Task.sleep(
                    nanoseconds: pollingIntervalNanoseconds
                )
            } catch {
                break
            }
        }
    }

    // MARK: - Detect Agent Changes

    private func reportChanges(_ detectedAgents: Set<AgentType>) {

        let startedAgents = detectedAgents.subtracting(activeAgents)

        let stoppedAgents = activeAgents.subtracting(detectedAgents)

        for agent in startedAgents.sorted(by: {
            $0.rawValue < $1.rawValue
        }) {
            print("🟢 Agent Started: \(agent.rawValue)")
        }

        for agent in stoppedAgents.sorted(by: {
            $0.rawValue < $1.rawValue
        }) {
            print("🔴 Agent Stopped: \(agent.rawValue)")
        }

        activeAgents = detectedAgents
    }
}
