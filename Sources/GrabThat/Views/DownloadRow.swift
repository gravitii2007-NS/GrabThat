import AppKit
import SwiftUI

struct DownloadRow: View {
    @ObservedObject var item: DownloadItem
    @EnvironmentObject private var manager: DownloadManager

    var body: some View {
        HStack(spacing: 12) {
            Thumbnail(url: item.thumbnail, kind: item.options.kind)
                .frame(width: 96, height: 54)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .fontWeight(.medium)

                Text(item.statusText)
                    .font(.caption)
                    .foregroundStyle(statusColor)
                    .lineLimit(2)
                    .textSelection(.enabled)

                if item.state == .downloading || item.state == .processing {
                    if item.state == .processing {
                        ProgressView().progressViewStyle(.linear)
                    } else {
                        ProgressView(value: item.fraction)
                    }
                }
            }

            Spacer(minLength: 8)

            buttons
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Copy link") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.url, forType: .string)
            }
            Button("Show in Finder") { manager.showInFinder(item) }
            Divider()
            Button("Remove from list") { manager.remove(item) }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        HStack(spacing: 6) {
            switch item.state {
            case .queued, .downloading, .processing:
                iconButton("xmark.circle.fill", help: "Cancel") { manager.cancel(item) }
            case .finished:
                iconButton("magnifyingglass.circle.fill", help: "Show in Finder") { manager.showInFinder(item) }
                iconButton("trash.circle", help: "Remove from list") { manager.remove(item) }
            case .failed, .cancelled:
                iconButton("arrow.clockwise.circle.fill", help: "Try again") { manager.retry(item) }
                iconButton("trash.circle", help: "Remove from list") { manager.remove(item) }
            }
        }
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title2)
        }
        .buttonStyle(.borderless)
        .help(help)
    }

    private var statusColor: Color {
        switch item.state {
        case .failed: return .red
        case .finished: return .green
        default: return .secondary
        }
    }
}

struct Thumbnail: View {
    let url: URL?
    let kind: MediaKind

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(.quaternary)
            if let url {
                AsyncImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    ProgressView().controlSize(.small)
                }
            } else {
                Image(systemName: kind == .audio ? "music.note" : "film")
                    .foregroundStyle(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
