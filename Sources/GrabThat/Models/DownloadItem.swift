import Foundation

@MainActor
final class DownloadItem: ObservableObject, Identifiable {
    enum State: Equatable {
        case queued
        case downloading
        case processing
        case finished
        case failed(String)
        case cancelled

        var isActive: Bool { self == .downloading || self == .processing }
        var canRetry: Bool {
            if case .failed = self { return true }
            return self == .cancelled
        }
    }

    let id = UUID()
    let url: String
    let options: DownloadOptions

    @Published var title: String
    @Published var thumbnail: URL?
    @Published var state: State = .queued
    @Published var fraction: Double = 0
    @Published var speed: Double?
    @Published var eta: Double?
    @Published var playlistIndex: Int?
    @Published var playlistCount: Int?
    @Published var files: [URL] = []

    var runner: RunningProcess?
    private var lastError: String?
    private var lastStderrLine: String?

    init(url: String, options: DownloadOptions, title: String?, thumbnail: URL?) {
        self.url = url
        self.options = options
        self.title = title ?? url
        self.thumbnail = thumbnail
    }

    func resetForRetry() {
        state = .queued
        fraction = 0
        speed = nil
        eta = nil
        playlistIndex = nil
        playlistCount = nil
        lastError = nil
        lastStderrLine = nil
    }

    /// Handles one line printed by yt-dlp.
    func handle(line: String, isError: Bool) {
        guard state != .cancelled else { return }

        if let file = YTDLP.parseFile(line) {
            if !files.contains(file) { files.append(file) }
            return
        }

        if let update = YTDLP.parseProgress(line) {
            switch update.stage {
            case .downloading:
                state = .downloading
                if let value = update.fraction { fraction = value }
                speed = update.speed
                eta = update.eta
            case .processing:
                state = .processing
                fraction = 1
                speed = nil
                eta = nil
            }
            if let index = update.playlistIndex { playlistIndex = index }
            if let count = update.playlistCount { playlistCount = count }
            if let newTitle = update.title, title == url || options.downloadPlaylist == false {
                title = newTitle
            }
            if thumbnail == nil, let thumb = update.thumbnail { thumbnail = thumb }
            return
        }

        if isError {
            if line.hasPrefix("ERROR:") {
                lastError = YTDLP.cleanError(line)
            } else {
                lastStderrLine = line
            }
        }
    }

    func finish(status: Int32) {
        guard state != .cancelled else { return }
        if status == 0 {
            state = .finished
            fraction = 1
            speed = nil
            eta = nil
        } else {
            state = .failed(lastError ?? lastStderrLine ?? "yt-dlp stopped with code \(status).")
        }
    }

    var statusText: String {
        switch state {
        case .queued:
            return "Waiting"
        case .downloading:
            var parts: [String] = ["\(Int(fraction * 100))%"]
            if let speed, speed > 0 { parts.append(Formatters.speed(speed)) }
            if let eta, eta > 0 { parts.append("\(Formatters.duration(eta)) left") }
            if let playlistIndex, let playlistCount, playlistCount > 1 {
                parts.append("item \(playlistIndex) of \(playlistCount)")
            }
            return parts.joined(separator: " · ")
        case .processing:
            return "Finishing up…"
        case .finished:
            return files.count > 1 ? "Done · \(files.count) files" : "Done"
        case .failed(let message):
            return message
        case .cancelled:
            return "Cancelled"
        }
    }
}
