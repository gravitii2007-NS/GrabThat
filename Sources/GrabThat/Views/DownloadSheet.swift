import SwiftUI

/// Shown after a link is read: pick video or audio, quality and so on.
struct DownloadSheet: View {
    let pending: PendingDownload

    @EnvironmentObject private var manager: DownloadManager
    @Environment(\.dismiss) private var dismiss
    @State private var options = AppSettings.defaultOptions()

    private var info: MediaInfo { pending.info }

    private var heights: [Int] {
        let available = info.availableHeights
        return available.isEmpty ? VideoQuality.standardHeights : available
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(16)

            Form {
                Picker("Save as", selection: $options.kind) {
                    ForEach(MediaKind.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                if options.kind == .video {
                    videoSection
                } else {
                    Picker("Audio format", selection: $options.audioFormat) {
                        ForEach(AudioFormat.allCases) { Text($0.label).tag($0) }
                    }
                }

                if info.isPlaylist {
                    Toggle("Download all \(info.itemCount) items", isOn: $options.downloadPlaylist)
                }

                LabeledContent("Save to") {
                    HStack {
                        Text(options.outputFolder.path)
                            .lineLimit(1)
                            .truncationMode(.head)
                            .foregroundStyle(.secondary)
                        Button("Change…") {
                            if let folder = AppSettings.chooseFolder(startingAt: options.outputFolder) {
                                options.outputFolder = folder
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Download") {
                    manager.add(url: pending.url, options: options, title: info.displayTitle, thumbnail: info.thumbnailURL)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 520)
        .onAppear(perform: adjustDefaults)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Thumbnail(url: info.thumbnailURL, kind: options.kind)
                .frame(width: 160, height: 90)
            VStack(alignment: .leading, spacing: 4) {
                Text(info.displayTitle)
                    .font(.headline)
                    .lineLimit(3)
                if let author = info.author {
                    Text(author).foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    if let duration = info.durationText { Text(duration) }
                    if info.isPlaylist { Text("\(info.itemCount) items") }
                    if let site = info.extractor { Text(site) }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var videoSection: some View {
        Picker("Quality", selection: $options.maxHeight) {
            Text(VideoQuality.label(for: 0)).tag(0)
            ForEach(heights, id: \.self) { height in
                Text(VideoQuality.label(for: height)).tag(height)
            }
        }

        Picker("Format", selection: $options.container) {
            ForEach(VideoContainer.allCases) { Text($0.label).tag($0) }
        }

        Toggle(isOn: $options.preferCompatible) {
            Text("Mac-friendly video")
            Text("H.264, plays in QuickTime and Photos. On YouTube this usually means 1080p at most.")
        }

        Toggle("Subtitles", isOn: $options.subtitles)
        if options.subtitles {
            TextField("Languages", text: $options.subtitleLanguages, prompt: Text("en, es, fr"))
            Toggle("Put subtitles inside the video file", isOn: $options.embedSubtitles)
        }
    }

    /// Makes sure the saved quality is one this link offers, and defaults
    /// to the whole playlist when the link is only a playlist.
    private func adjustDefaults() {
        if options.maxHeight != 0 && !heights.contains(options.maxHeight) {
            options.maxHeight = heights.first(where: { $0 <= options.maxHeight }) ?? 0
        }
        if info.isPlaylist && !pending.url.contains("v=") {
            options.downloadPlaylist = true
        }
    }
}
