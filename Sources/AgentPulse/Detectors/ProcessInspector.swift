import Foundation
import Darwin

final class ProcessInspector {

    func listRunningProcesses() throws -> [AgentProcess] {

        let process = Process()

        process.executableURL = URL(
            fileURLWithPath: "/bin/ps"
        )

        process.arguments = [
            "-axo",
            "pid=,ppid=,lstart=,tty=,comm=,args="
        ]

        let outputPipe = Pipe()

        process.standardOutput = outputPipe
        process.standardError = FileHandle.nullDevice

        try process.run()

        let output = outputPipe.fileHandleForReading.readDataToEndOfFile()

        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw ProcessInspectorError.commandFailed
        }

        guard let processList = String(
            data: output,
            encoding: .utf8
        ) else {
            throw ProcessInspectorError.invalidOutput
        }

        return processList
            .components(separatedBy: .newlines)
            .compactMap { line -> AgentProcess? in
                guard let parsed = parseProcessLine(line) else { return nil }
                let executable = Self.executablePath(for: parsed.pid) ?? parsed.executable
                return AgentProcess(
                    pid: parsed.pid,
                    parentPID: parsed.parentPID,
                    startedAt: parsed.startedAt,
                    executable: executable,
                    commandLine: parsed.commandLine,
                    terminal: parsed.terminal
                )
            }
    }

    private static func executablePath(for pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let length = buffer.withUnsafeMutableBufferPointer { pointer in
            proc_pidpath(pid, pointer.baseAddress, UInt32(pointer.count))
        }
        guard length > 0 else { return nil }
        let pathBytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: pathBytes, as: UTF8.self)
    }

    func parseProcessLine(_ line: String) -> AgentProcess? {

        let components = line.split(
            maxSplits: 9,
            omittingEmptySubsequences: true,
            whereSeparator: { $0.isWhitespace }
        )

        // PID, PPID, five lstart fields, TTY, and executable precede args.
        guard components.count >= 9,
              let pid = Int32(components[0]),
              let parentPID = Int32(components[1]) else {
            return nil
        }

        let startedAt = components[2...6].joined(separator: " ")
        let terminalValue = String(components[7])
        let executable = String(components[8])
        let commandLine = components.count > 9
            ? components[9...].joined(separator: " ")
            : executable

        return AgentProcess(
            pid: pid,
            parentPID: parentPID,
            startedAt: startedAt,
            executable: executable,
            commandLine: commandLine,
            terminal: terminalValue == "??" ? nil : terminalValue
        )
    }
}

enum ProcessInspectorError: Error {
    case commandFailed
    case invalidOutput
}
