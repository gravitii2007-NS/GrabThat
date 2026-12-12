import Foundation

/// The parts of `yt-dlp -J --flat-playlist` output that GrabThat shows.
struct MediaInfo: Decodable {
    let id: String?
    let title: String?
    let uploader: String?
    let channel: String?
    let duration: Double?
    let thumbnail: String?
    let thumbnails: [Thumbnail]?
    let type: String?
    let formats: [Format]?
    let entries: [Entry?]?
    let playlistCount: Int?
    let extractor: String?

    struct Thumbnail: Decodable {
        let url: String?
    }

    struct Format: Decodable {
        let height: Int?
        let vcodec: String?
    }

    struct Entry: Decodable {
        let id: String?
        let title: String?
    }

    enum CodingKeys: String, CodingKey {
        case id, title, uploader, channel, duration, thumbnail, thumbnails, formats, entries, extractor
        case type = "_type"
        case playlistCount = "playlist_count"
    }

    var isPlaylist: Bool { type == "playlist" }

    var itemCount: Int {
        playlistCount ?? entries?.compactMap { $0 }.count ?? 0
    }

    var displayTitle: String { title ?? id ?? "Untitled" }

    var author: String? { uploader ?? channel }

    var thumbnailURL: URL? {
        if let thumbnail, let url = URL(string: thumbnail) { return url }
        if let last = thumbnails?.last(where: { $0.url != nil })?.url { return URL(string: last) }
        return nil
    }

    /// Video heights this link actually offers, highest first.
    var availableHeights: [Int] {
        let heights = (formats ?? []).compactMap { format -> Int? in
            guard let height = format.height, height > 0 else { return nil }
            if let vcodec = format.vcodec, vcodec == "none" { return nil }
            return height
        }
        return Array(Set(heights)).sorted(by: >)
    }

    var durationText: String? {
        guard let duration, duration > 0 else { return nil }
        return Formatters.duration(duration)
    }
}

enum Formatters {
    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static func speed(_ bytesPerSecond: Double) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytesPerSecond), countStyle: .file) + "/s"
    }
}
