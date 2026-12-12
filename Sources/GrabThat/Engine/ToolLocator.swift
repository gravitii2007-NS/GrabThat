import Foundation

/// The command line tools GrabThat drives. yt-dlp and ffmpeg are required;
/// deno is what yt-dlp uses to solve YouTube's JavaScript challenges.
struct Tools: Equatable {
    var ytdlp: URL?
    var ffmpeg: URL?
    var deno: URL?
    var brew: URL?

    var isReady: Bool { ytdlp != nil && ffmpeg != nil }

    var missingRequired: [String] {
        var names: [String] = []
        if ytdlp == nil { names.append("yt-dlp") }
        if ffmpeg == nil { names.append("ffmpeg") }
        return names
    }

    /// True when yt-dlp was installed by Homebrew, which means it must be
    /// updated with `brew upgrade` rather than `yt-dlp -U`.
    var ytdlpIsFromHomebrew: Bool {
        guard let ytdlp else { return false }
        return ytdlp.resolvingSymlinksInPath().path.contains("/Cellar/")
    }
}

enum ToolLocator {
    /// Apps launched from Finder get a minimal PATH, so look in the usual
    /// install locations ourselves.
    static var searchDirectories: [String] {
        let home = NSHomeDirectory()
        return [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            home + "/.deno/bin",
            home + "/.local/bin",
            "/usr/bin",
        ]
    }

    static func find(_ name: String) -> URL? {
        for directory in searchDirectories {
            let path = directory + "/" + name
            if FileManager.default.isExecutableFile(atPath: path) {
                return URL(fileURLWithPath: path)
            }
        }
        return nil
    }

    static func locate() -> Tools {
        Tools(
            ytdlp: find("yt-dlp"),
            ffmpeg: find("ffmpeg"),
            deno: find("deno"),
            brew: find("brew")
        )
    }

    /// Environment for child processes, with the tool folders on PATH so
    /// yt-dlp can find deno and ffmpeg on its own too.
    static var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        let existing = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = searchDirectories.joined(separator: ":") + ":" + existing
        // Homebrew should not stop to ask questions or auto-update mid-run.
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        env["HOMEBREW_NO_ENV_HINTS"] = "1"
        return env
    }
}
