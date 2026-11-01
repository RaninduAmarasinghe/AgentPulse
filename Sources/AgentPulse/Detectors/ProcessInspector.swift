import Foundation

final class ProcessInspector {

    func listRunningProcesses() throws -> [AgentProcess] {

        let process = Process()

        process.executableURL = URL(
            fileURLWithPath: "/bin/ps"
        )

        process.arguments = [
            "-axo",
            "pid=,ppid=,comm=,args="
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
            .compactMap { parseProcessLine($0) }
    }

    private func parseProcessLine(_ line: String) -> AgentProcess? {

        let components = line.split(
            maxSplits: 3,
            omittingEmptySubsequences: true,
            whereSeparator: { $0.isWhitespace }
        )

        guard components.count >= 3,
              let pid = Int32(components[0]),
              let parentPID = Int32(components[1]) else {
            return nil
        }

        let executable = String(components[2])

        let commandLine: String

        if components.count > 3 {
            commandLine = String(components[3])
        } else {
            commandLine = executable
        }

        return AgentProcess(
            pid: pid,
            parentPID: parentPID,
            executable: executable,
            commandLine: commandLine
        )
    }
}

enum ProcessInspectorError: Error {
    case commandFailed
    case invalidOutput
}