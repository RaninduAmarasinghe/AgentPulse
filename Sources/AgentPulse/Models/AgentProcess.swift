import Foundation

struct AgentProcess: Identifiable, Sendable {

    let pid: Int32
    let parentPID: Int32
    /// Stable for the lifetime of this process, so a reused PID is a new identity.
    let startedAt: String
    let executable: String
    let commandLine: String
    /// `nil` when `ps` reports no controlling terminal (`??`).
    let terminal: String?

    var id: Int32 {
        pid
    }

    /// Parses the local timestamp emitted by `ps lstart`. The weekday is
    /// intentionally ignored because it adds no identity information.
    var startedAtDate: Date? {
        let fields = startedAt.split(whereSeparator: \.isWhitespace)
        guard fields.count == 5 else { return nil }
        let timestamp = fields[1...].joined(separator: " ")
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "MMM d HH:mm:ss yyyy"
        return formatter.date(from: timestamp)
    }
}
