import Foundation

/// A handle that lets the UI cancel a running process.
final class RunningProcess {
    fileprivate let process = Process()

    func terminate() {
        if process.isRunning {
            process.terminate()
        }
    }
}

enum ProcessRunner {
    struct Output {
        let status: Int32
        let stdout: String
        let stderr: String
    }

    /// Runs a command to completion and returns everything it printed.
    static func run(_ executable: URL, _ arguments: [String]) async throws -> Output {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.environment = ToolLocator.environment

            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            let collector = OutputCollector()
            let group = DispatchGroup()

            // Read both pipes on background threads so a chatty process can
            // never fill a pipe buffer and stall.
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                collector.setStdout(outPipe.fileHandleForReading.readDataToEndOfFile())
                group.leave()
            }
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                collector.setStderr(errPipe.fileHandleForReading.readDataToEndOfFile())
                group.leave()
            }

            process.terminationHandler = { finished in
                group.notify(queue: .global()) {
                    continuation.resume(returning: Output(
                        status: finished.terminationStatus,
                        stdout: collector.stdoutString,
                        stderr: collector.stderrString
                    ))
                }
            }

            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                try? outPipe.fileHandleForWriting.close()
                try? errPipe.fileHandleForWriting.close()
                continuation.resume(throwing: error)
            }
        }
    }

    /// Runs a command and hands each line of output to `onLine` as it
    /// arrives (on a background thread). Returns the exit status.
    static func stream(
        _ executable: URL,
        _ arguments: [String],
        handle: RunningProcess,
        onLine: @escaping (_ line: String, _ isError: Bool) -> Void
    ) async throws -> Int32 {
        try await withCheckedThrowingContinuation { continuation in
            let process = handle.process
            process.executableURL = executable
            process.arguments = arguments
            process.environment = ToolLocator.environment

            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            let group = DispatchGroup()

            func pump(_ fileHandle: FileHandle, isError: Bool) {
                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    var buffer = Data()
                    while true {
                        let chunk = fileHandle.availableData
                        if chunk.isEmpty { break }
                        buffer.append(chunk)
                        // yt-dlp may use \r or \n between progress updates.
                        while let index = buffer.firstIndex(where: { $0 == 0x0A || $0 == 0x0D }) {
                            let lineData = buffer.subdata(in: buffer.startIndex..<index)
                            buffer = buffer.subdata(in: buffer.index(after: index)..<buffer.endIndex)
                            let line = String(decoding: lineData, as: UTF8.self)
                            if !line.isEmpty { onLine(line, isError) }
                        }
                    }
                    if !buffer.isEmpty {
                        onLine(String(decoding: buffer, as: UTF8.self), isError)
                    }
                    group.leave()
                }
            }

            pump(outPipe.fileHandleForReading, isError: false)
            pump(errPipe.fileHandleForReading, isError: true)

            process.terminationHandler = { finished in
                group.notify(queue: .global()) {
                    continuation.resume(returning: finished.terminationStatus)
                }
            }

            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                try? outPipe.fileHandleForWriting.close()
                try? errPipe.fileHandleForWriting.close()
                continuation.resume(throwing: error)
            }
        }
    }
}

/// Thread-safe holder for the output of `ProcessRunner.run`.
private final class OutputCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var out = Data()
    private var err = Data()

    func setStdout(_ data: Data) { lock.lock(); out = data; lock.unlock() }
    func setStderr(_ data: Data) { lock.lock(); err = data; lock.unlock() }

    var stdoutString: String {
        lock.lock(); defer { lock.unlock() }
        return String(decoding: out, as: UTF8.self)
    }

    var stderrString: String {
        lock.lock(); defer { lock.unlock() }
        return String(decoding: err, as: UTF8.self)
    }
}
