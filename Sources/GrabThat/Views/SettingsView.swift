import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings()
                .tabItem { Label("Downloads", systemImage: "arrow.down.circle") }
            EngineSettings()
                .tabItem { Label("Engine", systemImage: "gearshape.2") }
        }
        .frame(width: 560, height: 520)
    }
}

private struct GeneralSettings: View {
    @AppStorage(SettingsKey.kind) private var kind: MediaKind = .video
    @AppStorage(SettingsKey.maxHeight) private var maxHeight = 0
    @AppStorage(SettingsKey.container) private var container: VideoContainer = .mp4
    @AppStorage(SettingsKey.preferCompatible) private var preferCompatible = true
    @AppStorage(SettingsKey.audioFormat) private var audioFormat: AudioFormat = .mp3
    @AppStorage(SettingsKey.subtitles) private var subtitles = false
    @AppStorage(SettingsKey.subtitleLanguages) private var subtitleLanguages = "en"
    @AppStorage(SettingsKey.embedSubtitles) private var embedSubtitles = true
    @AppStorage(SettingsKey.playlistByDefault) private var playlistByDefault = false
    @AppStorage(SettingsKey.cookieBrowser) private var cookieBrowser: CookieBrowser = .off
    @AppStorage(SettingsKey.outputFolder) private var outputFolder = AppSettings.defaultFolder.path
    @AppStorage(SettingsKey.oneClickMode) private var oneClickMode = false
    @AppStorage(SettingsKey.maxConcurrent) private var maxConcurrent = 2

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $oneClickMode) {
                    Text("One-click mode")
                    Text("Skip the options window and download straight away with these settings.")
                }
                Picker("Save as", selection: $kind) {
                    ForEach(MediaKind.allCases) { Text($0.label).tag($0) }
                }
                Picker("Video quality", selection: $maxHeight) {
                    Text(VideoQuality.label(for: 0)).tag(0)
                    ForEach(VideoQuality.standardHeights, id: \.self) { Text(VideoQuality.label(for: $0)).tag($0) }
                }
                Picker("Video format", selection: $container) {
                    ForEach(VideoContainer.allCases) { Text($0.label).tag($0) }
                }
                Toggle(isOn: $preferCompatible) {
                    Text("Mac-friendly video")
                    Text("H.264, plays in QuickTime and Photos. Turn off for 4K and 8K from YouTube.")
                }
                Picker("Audio format", selection: $audioFormat) {
                    ForEach(AudioFormat.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Download whole playlist when a video link is part of one", isOn: $playlistByDefault)
            } header: {
                Text("Defaults")
            }

            Section("Subtitles") {
                Toggle("Download subtitles", isOn: $subtitles)
                TextField("Languages", text: $subtitleLanguages, prompt: Text("en, es, fr"))
                    .disabled(!subtitles)
                Toggle("Put subtitles inside the video file", isOn: $embedSubtitles)
                    .disabled(!subtitles)
            }

            Section("Where and how") {
                LabeledContent("Save to") {
                    HStack {
                        Text(outputFolder)
                            .lineLimit(1)
                            .truncationMode(.head)
                            .foregroundStyle(.secondary)
                        Button("Change…") {
                            if let folder = AppSettings.chooseFolder(startingAt: URL(fileURLWithPath: outputFolder)) {
                                outputFolder = folder.path
                            }
                        }
                    }
                }
                Stepper("Downloads at once: \(maxConcurrent)", value: $maxConcurrent, in: 1...5)
                Picker(selection: $cookieBrowser) {
                    ForEach(CookieBrowser.allCases) { Text($0.label).tag($0) }
                } label: {
                    Text("Use sign-in from")
                    Text("For private or age-restricted videos. Uses the cookies of a browser where you're signed in.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct EngineSettings: View {
    @EnvironmentObject private var manager: DownloadManager

    var body: some View {
        Form {
            Section {
                toolRow("yt-dlp", url: manager.tools.ytdlp, detail: manager.ytdlpVersion.map { "Version \($0)" }, required: true)
                toolRow("ffmpeg", url: manager.tools.ffmpeg, detail: nil, required: true)
                toolRow("deno", url: manager.tools.deno, detail: manager.tools.deno == nil ? "Needed for YouTube" : nil, required: false)
            } header: {
                Text("Download engine")
            } footer: {
                Text("YouTube and other sites change often. If downloads start failing, press Update yt-dlp first.")
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Button("Check again") { Task { await manager.refreshTools() } }
                    Button("Update yt-dlp") { Task { await manager.updateEngine() } }
                        .disabled(manager.tools.ytdlp == nil)
                    Button("Install with Homebrew") { Task { await manager.installWithHomebrew() } }
                        .disabled(manager.tools.brew == nil)
                        .help("Runs: brew install yt-dlp ffmpeg deno")
                    if manager.isEngineBusy {
                        ProgressView().controlSize(.small)
                    }
                }
                .disabled(manager.isEngineBusy)

                if manager.tools.brew == nil {
                    Text("Homebrew isn't installed. Get it from brew.sh, then press Install with Homebrew.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if !manager.engineLog.isEmpty {
                    ScrollView {
                        Text(manager.engineLog)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 160)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func toolRow(_ name: String, url: URL?, detail: String?, required: Bool) -> some View {
        HStack {
            Image(systemName: url != nil ? "checkmark.circle.fill" : (required ? "xmark.circle.fill" : "exclamationmark.circle.fill"))
                .foregroundStyle(url != nil ? Color.green : (required ? Color.red : Color.orange))
            VStack(alignment: .leading) {
                Text(name).fontWeight(.medium)
                Text(url?.path ?? "Not found")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
