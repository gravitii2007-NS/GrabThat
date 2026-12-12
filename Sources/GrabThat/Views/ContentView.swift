import AppKit
import SwiftUI

/// A link that has been read and is waiting for the user to pick options.
struct PendingDownload: Identifiable {
    let id = UUID()
    let url: String
    let info: MediaInfo
}

struct ContentView: View {
    @EnvironmentObject private var manager: DownloadManager
    @AppStorage(SettingsKey.oneClickMode) private var oneClickMode = false
    @AppStorage(SettingsKey.cookieBrowser) private var cookieBrowser: CookieBrowser = .off

    @State private var link = ""
    @State private var isReadingLink = false
    @State private var errorText: String?
    @State private var pending: PendingDownload?

    var body: some View {
        VStack(spacing: 0) {
            if !manager.tools.isReady {
                EngineMissingBanner()
            }

            linkBar
                .padding(12)

            if let errorText {
                Text(errorText)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .textSelection(.enabled)
            }

            Divider()

            if manager.items.isEmpty {
                ContentUnavailableView(
                    "No downloads yet",
                    systemImage: "arrow.down.circle",
                    description: Text("Paste a video, playlist or channel link above.")
                )
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(manager.items) { item in
                        DownloadRow(item: item)
                    }
                }
                .listStyle(.inset)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Toggle(isOn: $oneClickMode) {
                    Label("One-click", systemImage: "bolt.fill")
                }
                .help("One-click mode downloads right away with your saved settings")

                Button {
                    manager.clearFinished()
                } label: {
                    Label("Clear finished", systemImage: "checkmark.circle")
                }
                .help("Remove finished and cancelled downloads from the list")
                .disabled(!manager.items.contains { $0.state == .finished || $0.state == .cancelled })

                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .sheet(item: $pending) { pending in
            DownloadSheet(pending: pending)
                .environmentObject(manager)
        }
    }

    private var linkBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "link")
                .foregroundStyle(.secondary)
            TextField("Paste a video, playlist or channel link", text: $link)
                .textFieldStyle(.roundedBorder)
                .onSubmit(submit)
                .disabled(isReadingLink)

            Button("Paste", action: pasteAndSubmit)
                .disabled(isReadingLink || !manager.tools.isReady)

            Button(action: submit) {
                if isReadingLink {
                    ProgressView().controlSize(.small)
                } else {
                    Text(oneClickMode ? "Download" : "Continue")
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(trimmedLink.isEmpty || isReadingLink || !manager.tools.isReady)
        }
    }

    private var trimmedLink: String {
        link.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func pasteAndSubmit() {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        link = text
        submit()
    }

    private func submit() {
        let url = trimmedLink
        guard !url.isEmpty, !isReadingLink else { return }
        guard let parsed = URL(string: url), let scheme = parsed.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            errorText = "That doesn't look like a web link. Copy the address from your browser and try again."
            return
        }
        errorText = nil

        if oneClickMode {
            manager.add(url: url, options: AppSettings.defaultOptions())
            link = ""
            return
        }

        isReadingLink = true
        Task {
            do {
                let info = try await YTDLP.fetchInfo(url: url, tools: manager.tools, cookieBrowser: cookieBrowser)
                pending = PendingDownload(url: url, info: info)
                link = ""
            } catch {
                errorText = error.localizedDescription
            }
            isReadingLink = false
        }
    }
}

struct EngineMissingBanner: View {
    @EnvironmentObject private var manager: DownloadManager

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 4) {
                Text("GrabThat needs \(manager.tools.missingRequired.joined(separator: " and ")) to download.")
                    .fontWeight(.semibold)
                Text("Open Settings > Engine and press Install, or run this in Terminal: brew install yt-dlp ffmpeg deno")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer()
            Button("Check again") {
                Task { await manager.refreshTools() }
            }
            SettingsLink {
                Text("Open Settings")
            }
        }
        .padding(12)
        .background(.yellow.opacity(0.12))
    }
}
