
import Foundation

actor AgentMonitor {

    private let detector: AgentDetector

    private let sessionManager: SessionManager

    private let pollingIntervalNanoseconds: UInt64

    private var monitoringTask: Task<Void, Never>?

    init(
        detector: AgentDetector = AgentDetector(),
        sessionManager: SessionManager? = nil,
        pollingIntervalNanoseconds: UInt64 = 2_000_000_000
    ) throws {
        self.detector = detector
        self.sessionManager = try sessionManager ?? SessionManager(
            repository: JSONSessionRepository()
        )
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

                let detectedProcesses = try detector.detectAgents()

                let events = try sessionManager.synchronize(
                    with: detectedProcesses
                )

                reportSessionEvents(events)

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

    // MARK: - Report Session Events

    private func reportSessionEvents(_ events: [SessionEvent]) {

        for event in events {

            switch event {

            case .started(let session):

                print("""
                
                🟢 Agent Session Started
                   Agent: \(session.agentType.rawValue)
                   PID: \(session.processIdentity.pid)
                   Session ID: \(session.id)
                
                """)

            case .ended(let session):

                print("""
                
                🔴 Agent Session Completed
                   Agent: \(session.agentType.rawValue)
                   PID: \(session.processIdentity.pid)
                   Duration: \(formatDuration(session.duration))
                
                """)
            }
        }
    }

    // MARK: - Format Duration

    private func formatDuration(_ duration: TimeInterval) -> String {

        let totalSeconds = Int(duration)

        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        return String(
            format: "%02d:%02d:%02d",
            hours,
            minutes,
            seconds
        )
    }
}
