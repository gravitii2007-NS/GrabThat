import Foundation

enum MediaKind: String, CaseIterable, Identifiable {
    case video, audio
    var id: String { rawValue }
    var label: String { self == .video ? "Video" : "Audio only" }
}

enum VideoContainer: String, CaseIterable, Identifiable {
    case mp4, mkv
    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
}

enum AudioFormat: String, CaseIterable, Identifiable {
    case mp3, m4a, opus, wav
    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
}

enum CookieBrowser: String, CaseIterable, Identifiable {
    case off = "", safari, chrome, firefox, brave, edge
    var id: String { rawValue }
    var label: String {
        switch self {
        case .off: return "Don't use"
        case .safari: return "Safari"
        case .chrome: return "Chrome"
        case .firefox: return "Firefox"
        case .brave: return "Brave"
        case .edge: return "Edge"
        }
    }
}

/// Everything that decides how one link is downloaded.
struct DownloadOptions {
    var kind: MediaKind = .video
    /// Highest video height to allow, or 0 for the best available.
    var maxHeight: Int = 0
    var container: VideoContainer = .mp4
    /// Prefer H.264/AAC so files play in QuickTime and Photos.
    var preferCompatible: Bool = true
    var audioFormat: AudioFormat = .mp3
    var subtitles: Bool = false
    var subtitleLanguages: String = "en"
    var embedSubtitles: Bool = true
    var downloadPlaylist: Bool = false
    var cookieBrowser: CookieBrowser = .off
    var outputFolder: URL = AppSettings.defaultFolder
}

enum VideoQuality {
    static let standardHeights = [4320, 2160, 1440, 1080, 720, 480, 360]

    static func label(for height: Int) -> String {
        switch height {
        case 0: return "Best available"
        case 4320: return "8K (4320p)"
        case 2160: return "4K (2160p)"
        case 1440: return "1440p"
        default: return "\(height)p"
        }
    }
}
