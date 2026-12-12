import AppKit
import Foundation

/// UserDefaults keys. Views bind to these with @AppStorage.
enum SettingsKey {
    static let kind = "defaultKind"
    static let maxHeight = "defaultMaxHeight"
    static let container = "defaultContainer"
    static let preferCompatible = "preferCompatible"
    static let audioFormat = "defaultAudioFormat"
    static let subtitles = "subtitles"
    static let subtitleLanguages = "subtitleLanguages"
    static let embedSubtitles = "embedSubtitles"
    static let playlistByDefault = "playlistByDefault"
    static let cookieBrowser = "cookieBrowser"
    static let outputFolder = "outputFolder"
    static let oneClickMode = "oneClickMode"
    static let maxConcurrent = "maxConcurrent"
}

enum AppSettings {
    static var defaultFolder: URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        return downloads.appendingPathComponent("GrabThat", isDirectory: true)
    }

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            SettingsKey.kind: MediaKind.video.rawValue,
            SettingsKey.maxHeight: 0,
            SettingsKey.container: VideoContainer.mp4.rawValue,
            SettingsKey.preferCompatible: true,
            SettingsKey.audioFormat: AudioFormat.mp3.rawValue,
            SettingsKey.subtitles: false,
            SettingsKey.subtitleLanguages: "en",
            SettingsKey.embedSubtitles: true,
            SettingsKey.playlistByDefault: false,
            SettingsKey.cookieBrowser: CookieBrowser.off.rawValue,
            SettingsKey.outputFolder: defaultFolder.path,
            SettingsKey.oneClickMode: false,
            SettingsKey.maxConcurrent: 2,
        ])
    }

    /// The saved defaults, used by one-click mode and to pre-fill the
    /// download sheet.
    static func defaultOptions() -> DownloadOptions {
        let d = UserDefaults.standard
        var o = DownloadOptions()
        o.kind = MediaKind(rawValue: d.string(forKey: SettingsKey.kind) ?? "") ?? .video
        o.maxHeight = d.integer(forKey: SettingsKey.maxHeight)
        o.container = VideoContainer(rawValue: d.string(forKey: SettingsKey.container) ?? "") ?? .mp4
        o.preferCompatible = d.bool(forKey: SettingsKey.preferCompatible)
        o.audioFormat = AudioFormat(rawValue: d.string(forKey: SettingsKey.audioFormat) ?? "") ?? .mp3
        o.subtitles = d.bool(forKey: SettingsKey.subtitles)
        o.subtitleLanguages = d.string(forKey: SettingsKey.subtitleLanguages) ?? "en"
        o.embedSubtitles = d.bool(forKey: SettingsKey.embedSubtitles)
        o.downloadPlaylist = d.bool(forKey: SettingsKey.playlistByDefault)
        o.cookieBrowser = CookieBrowser(rawValue: d.string(forKey: SettingsKey.cookieBrowser) ?? "") ?? .off
        if let path = d.string(forKey: SettingsKey.outputFolder), !path.isEmpty {
            o.outputFolder = URL(fileURLWithPath: path, isDirectory: true)
        }
        return o
    }

    static var maxConcurrent: Int {
        max(1, UserDefaults.standard.integer(forKey: SettingsKey.maxConcurrent))
    }

    @MainActor
    static func chooseFolder(startingAt start: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = start
        panel.prompt = "Choose"
        return panel.runModal() == .OK ? panel.url : nil
    }
}
