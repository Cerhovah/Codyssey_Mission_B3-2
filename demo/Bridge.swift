import Foundation

// Only the packaged Python entry point can be invoked. No shell or arbitrary script paths.
struct Bridge {
    let root: URL
    let python: URL
    enum Mode: String { case guided = "bridge.py", advanced = "live.py" }
    func run(_ data: Data, in repository: URL, mode: Mode = .advanced) throws -> Data {
        let child = Process()
        let input = Pipe()
        let output = Pipe()
        child.executableURL = python
        child.currentDirectoryURL = repository
        child.arguments = ["-I", "-B", root.appendingPathComponent("demo/" + mode.rawValue).path]
        child.environment = ProcessInfo.processInfo.environment.filter {
            !$0.key.hasPrefix("GIT_") && $0.key != "AI_API_KEY"
        }
        if mode == .guided {
            child.environment?["GIT_CONFIG_GLOBAL"] = "/dev/null"
            child.environment?["GIT_CONFIG_NOSYSTEM"] = "1"
        }
        child.standardInput = input
        child.standardOutput = output
        child.standardError = FileHandle.nullDevice
        try child.run()
        do {
            try input.fileHandleForWriting.write(contentsOf: data)
            try input.fileHandleForWriting.close()
        } catch {
            child.terminate()
            throw error
        }
        let bytes = output.fileHandleForReading.readDataToEndOfFile()
        child.waitUntilExit()
        guard child.terminationStatus == 0, !bytes.isEmpty else {
            throw CocoaError(.fileReadUnknown)
        }
        return bytes
    }
}
