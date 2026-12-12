import Foundation

enum EngineError: LocalizedError {
    case notInstalled
    case failed(String)
    case unreadableOutput

    var errorDescription: String? {
        switch self {
        case .notInstalled:
            return "yt-dlp and ffmpeg aren't installed yet. Open Settings > Engine to set them up."
        case .failed(let message):
            return message
        case .unreadableOutput:
            return "yt-dlp returned something GrabThat couldn't read. Try updating the engine in Settings."
        }
    }
}

/// One progress update parsed from yt-dlp's output.
struct ProgressUpdate {
    enum Stage { case downloading, processing }

    var stage: Stage
    var fraction: Double?
    var speed: Double?
    var eta: Double?
    var playlistIndex: Int?
    var playlistCount: Int?
    var title: String?
    var thumbnail: URL?
}

/// Builds yt-dlp command lines and reads what it prints back.
enum YTDLP {
    // Markers GrabThat asks yt-dlp to print, so its own output is easy to
    // tell apart from yt-dlp's log lines.
    static let progressMarker = "GTP|"
    static let postprocessMarker = "GTPP|"
    static let fileMarker = "GTF|"

    /// Reads title, formats and playlist entries without downloading.
    static func fetchInfo(url: String, tools: Tools, cookieBrowser: CookieBrowser) async throws -> MediaInfo {
        guard let ytdlp = tools.ytdlp else { throw EngineError.notInstalled }
        var args = ["-J", "--flat-playlist", "--no-warnings"]
        if cookieBrowser != .off {
            args += ["--cookies-from-browser", cookieBrowser.rawValue]
        }
        args += ["--", url]

        let output = try await ProcessRunner.run(ytdlp, args)
        guard output.status == 0 else {
            throw EngineError.failed(errorMessage(from: output.stderr) ?? "yt-dlp couldn't read that link.")
        }
        do {
            return try JSONDecoder().decode(MediaInfo.self, from: Data(output.stdout.utf8))
        } catch {
            throw EngineError.unreadableOutput
        }
    }

    static func downloadArguments(url: String, options: DownloadOptions, tools: Tools) -> [String] {
        var args: [String] = [
            "--newline",
            "--quiet",
            "--progress",
            "--no-warnings",
            "--ignore-config",
            "-P", options.outputFolder.path,
        ]

        if let ffmpeg = tools.ffmpeg {
            args += ["--ffmpeg-location", ffmpeg.path]
        }

        // Progress lines: stage|downloaded|total|estimate|speed|eta|index|count|thumbnail|title
        // Title goes last because it may itself contain "|".
        args += [
            "--progress-template",
            "download:\(progressMarker)%(progress.status)s|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s|%(info.playlist_index)s|%(info.n_entries)s|%(info.thumbnail)s|%(info.title)s",
            "--progress-template",
            "postprocess:\(postprocessMarker)%(progress.status)s|%(progress.postprocessor)s",
            "--print", "after_move:\(fileMarker)%(filepath)s",
        ]

        if options.downloadPlaylist {
            args += ["--yes-playlist", "-o", "%(playlist_title,playlist_id|Playlist)s/%(playlist_index)03d - %(title)s.%(ext)s"]
        } else {
            args += ["--no-playlist", "-o", "%(title)s [%(id)s].%(ext)s"]
        }

        switch options.kind {
        case .video:
            if options.maxHeight > 0 {
                let h = options.maxHeight
                args += ["-f", "bv*[height<=\(h)]+ba/b[height<=\(h)]/bv*+ba/b"]
            } else {
                args += ["-f", "bv*+ba/b"]
            }
            if options.preferCompatible {
                // H.264 video and AAC audio play everywhere on a Mac. On
                // YouTube this usually tops out at 1080p.
                args += ["-S", "vcodec:h264,res,acodec:m4a"]
            }
            args += ["--merge-output-format", options.container.rawValue]
            args += ["--embed-metadata"]

            if options.subtitles {
                let languages = options.subtitleLanguages.trimmingCharacters(in: .whitespaces)
                args += [
                    "--write-subs",
                    "--write-auto-subs",
                    "--sub-langs", languages.isEmpty ? "en" : languages,
                    "--convert-subs", "srt",
                ]
                if options.embedSubtitles {
                    args += ["--embed-subs"]
                }
            }

        case .audio:
            args += [
                "-f", "ba/b",
                "-x",
                "--audio-format", options.audioFormat.rawValue,
                "--audio-quality", "0",
                "--embed-metadata",
            ]
            if options.audioFormat == .mp3 || options.audioFormat == .m4a {
                args += ["--embed-thumbnail"]
            }
        }

        if options.cookieBrowser != .off {
            args += ["--cookies-from-browser", options.cookieBrowser.rawValue]
        }

        args += ["--", url]
        return args
    }

    static func parseProgress(_ line: String) -> ProgressUpdate? {
        if line.hasPrefix(postprocessMarker) {
            return ProgressUpdate(stage: .processing)
        }
        guard line.hasPrefix(progressMarker) else { return nil }

        let body = line.dropFirst(progressMarker.count)
        let parts = body.split(separator: "|", maxSplits: 9, omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 6 else { return nil }

        func number(_ index: Int) -> Double? {
            guard index < parts.count else { return nil }
            return Double(parts[index])
        }

        let downloaded = number(1)
        let total = number(2) ?? number(3)
        var update = ProgressUpdate(stage: parts[0] == "finished" ? .processing : .downloading)
        if let downloaded, let total, total > 0 {
            update.fraction = min(1, downloaded / total)
        }
        update.speed = number(4)
        update.eta = number(5)
        update.playlistIndex = number(6).map { Int($0) }
        update.playlistCount = number(7).map { Int($0) }
        if parts.count > 8, parts[8] != "NA" {
            update.thumbnail = URL(string: parts[8])
        }
        if parts.count > 9, parts[9] != "NA", !parts[9].isEmpty {
            update.title = parts[9]
        }
        return update
    }

    static func parseFile(_ line: String) -> URL? {
        guard line.hasPrefix(fileMarker) else { return nil }
        let path = String(line.dropFirst(fileMarker.count))
        return path.isEmpty ? nil : URL(fileURLWithPath: path)
    }

    /// Pulls the most useful error line out of yt-dlp's stderr.
    static func errorMessage(from stderr: String) -> String? {
        let lines = stderr.split(whereSeparator: \.isNewline).map(String.init)
        if let error = lines.last(where: { $0.hasPrefix("ERROR:") }) {
            return cleanError(error)
        }
        return lines.last.map(cleanError)
    }

    static func cleanError(_ line: String) -> String {
        var text = line
        if text.hasPrefix("ERROR: ") { text.removeFirst("ERROR: ".count) }
        return text.trimmingCharacters(in: .whitespaces)
    }

    static func version(tools: Tools) async -> String? {
        guard let ytdlp = tools.ytdlp,
              let output = try? await ProcessRunner.run(ytdlp, ["--version"]),
              output.status == 0 else { return nil }
        return output.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
