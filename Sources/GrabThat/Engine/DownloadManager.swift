import AppKit
import Foundation

/// Owns the download queue and runs yt-dlp for each item.
@MainActor
final class DownloadManager: ObservableObject {
    @Published private(set) var items: [DownloadItem] = []
    @Published private(set) var tools: Tools = ToolLocator.locate()
    @Published private(set) var ytdlpVersion: String?
    @Published private(set) var engineLog: String = ""
    @Published private(set) var isEngineBusy = false

    init() {
        Task { await refreshTools() }
    }

    // MARK: Engine

    func refreshTools() async {
        tools = ToolLocator.locate()
        ytdlpVersion = await YTDLP.version(tools: tools)
    }

    /// Installs yt-dlp, ffmpeg and deno with Homebrew.
    func installWithHomebrew() async {
        guard let brew = tools.brew else {
            engineLog = "Homebrew isn't installed. See https://brew.sh, then come back and press Check again."
            return
        }
        await runEngineCommand(brew, ["install", "yt-dlp", "ffmpeg", "deno"])
        await refreshTools()
    }

    /// Updates yt-dlp. Sites change often, so do this whenever downloads
    /// start failing.
    func updateEngine() async {
        if tools.ytdlpIsFromHomebrew, let brew = tools.brew {
            await runEngineCommand(brew, ["upgrade", "yt-dlp"])
        } else if let ytdlp = tools.ytdlp {
            await runEngineCommand(ytdlp, ["-U"])
        } else {
            engineLog = "yt-dlp isn't installed yet."
            return
        }
        await refreshTools()
    }

    private func runEngineCommand(_ executable: URL, _ arguments: [String]) async {
        isEngineBusy = true
        engineLog = "$ \(executable.lastPathComponent) \(arguments.joined(separator: " "))\n"
        let handle = RunningProcess()
        do {
            let status = try await ProcessRunner.stream(executable, arguments, handle: handle) { [weak self] line, _ in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        self?.engineLog += line + "\n"
                    }
                }
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.engineLog += status == 0 ? "\nDone." : "\nFinished with code \(status)."
                    self.isEngineBusy = false
                }
            }
        } catch {
            engineLog += "\nCouldn't run the command: \(error.localizedDescription)"
            isEngineBusy = false
        }
    }

    // MARK: Queue

    func add(url: String, options: DownloadOptions, title: String? = nil, thumbnail: URL? = nil) {
        let item = DownloadItem(url: url, options: options, title: title, thumbnail: thumbnail)
        items.insert(item, at: 0)
        startQueuedItems()
    }

    func cancel(_ item: DownloadItem) {
        item.state = .cancelled
        item.runner?.terminate()
        startQueuedItems()
    }

    func retry(_ item: DownloadItem) {
        item.resetForRetry()
        startQueuedItems()
    }

    func remove(_ item: DownloadItem) {
        if item.state.isActive || item.state == .queued {
            cancel(item)
        }
        items.removeAll { $0.id == item.id }
    }

    func clearFinished() {
        items.removeAll { $0.state == .finished || $0.state == .cancelled }
    }

    func showInFinder(_ item: DownloadItem) {
        let existing = item.files.filter { FileManager.default.fileExists(atPath: $0.path) }
        if existing.isEmpty {
            NSWorkspace.shared.open(item.options.outputFolder)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(existing)
        }
    }

    /// Starts waiting items, oldest first, up to the concurrency limit.
    private func startQueuedItems() {
        var active = items.filter { $0.state.isActive }.count
        let limit = AppSettings.maxConcurrent
        for item in items.reversed() where item.state == .queued {
            guard active < limit else { break }
            item.state = .downloading
            active += 1
            Task { await run(item) }
        }
    }

    private func run(_ item: DownloadItem) async {
        guard let ytdlp = tools.ytdlp, tools.ffmpeg != nil else {
            item.state = .failed(EngineError.notInstalled.localizedDescription)
            startQueuedItems()
            return
        }

        do {
            try FileManager.default.createDirectory(at: item.options.outputFolder, withIntermediateDirectories: true)
        } catch {
            item.state = .failed("Can't create the folder \(item.options.outputFolder.path).")
            startQueuedItems()
            return
        }

        let args = YTDLP.downloadArguments(url: item.url, options: item.options, tools: tools)
        let handle = RunningProcess()
        item.runner = handle

        do {
            let status = try await ProcessRunner.stream(ytdlp, args, handle: handle) { line, isError in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        item.handle(line: line, isError: isError)
                    }
                }
            }
            // Queue the result behind any output lines still waiting to be
            // handled on the main queue, so they arrive in order.
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    item.runner = nil
                    item.finish(status: status)
                    self.startQueuedItems()
                }
            }
        } catch {
            item.runner = nil
            item.state = .failed("Couldn't start yt-dlp: \(error.localizedDescription)")
            startQueuedItems()
        }
    }
}
