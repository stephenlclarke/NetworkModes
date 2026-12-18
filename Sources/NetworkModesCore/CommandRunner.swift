import Foundation

public struct CommandResult: Sendable {
    public let status: Int32
    public let output: String

    public init(status: Int32, output: String) {
        self.status = status
        self.output = output
    }

    func isMissingDefault(domain: String, key: String) -> Bool {
        status != 0 && (
            output.contains("Could not find key '\(key)' in domain '\(domain)'") ||
            output.contains("The domain/default pair of (\(domain), \(key)) does not exist") ||
            output.contains("Domain (\(domain)) not found")
        )
    }
}

public protocol SystemCommandRunning: Sendable {
    func run(_ command: SystemCommand) throws -> CommandResult
}

public struct CommandRunner: SystemCommandRunning {
    public init() {}

    public func run(_ command: SystemCommand) throws -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return CommandResult(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }

}

extension SystemCommandRunning {
    public func checked(_ command: SystemCommand) throws -> String {
        let result = try run(command)
        guard result.status == 0 else { throw ModeError.commandFailed(result.output.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return result.output
    }
}
