# GrabThat

A personal macOS app for downloading videos and audio from YouTube and many other sites. It's a native SwiftUI interface around two open-source tools: [yt-dlp](https://github.com/yt-dlp/yt-dlp), which does the downloading, and [ffmpeg](https://ffmpeg.org), which merges and converts files.

Personal use only, on my own Macs. It isn't for sale or distribution.

## What it does (v0.1, core app)

- Paste a link, then choose **Video** or **Audio only**.
- Pick the video quality (up to 4K or 8K when the site offers it) and the format (MP4 or MKV).
- **Mac-friendly mode** (on by default) prefers H.264 and AAC, so files play in QuickTime and Photos. Turn it off to get YouTube's 4K and 8K streams, which use VP9 or AV1.
- Save audio as MP3, M4A, Opus or WAV, with cover art and tags.
- Download a whole playlist or channel into its own folder.
- Get subtitles as separate .srt files or embedded in the video.
- A download queue with progress, speed and time left, plus cancel, retry and Show in Finder.
- **One-click mode** skips the options window and uses your saved defaults, much like Smart Mode in 4K Video Downloader.
- Optionally sign in using your browser's cookies, for private or age-restricted videos.
- Settings > Engine checks for the tools, installs them, and updates yt-dlp.

## Setup on a new Mac

1. **Install Apple's command line tools** (this gives you Swift). In Terminal:
   ```sh
   xcode-select --install
   ```
2. **Install Homebrew**, if you don't already have it, from https://brew.sh.
3. **Install the download engine:**
   ```sh
   brew install yt-dlp ffmpeg deno
   ```
   yt-dlp needs deno to handle YouTube's JavaScript checks.
4. **Build and install the app:**
   ```sh
   git clone https://github.com/gravitii2007-NS/GrabThat.git
   cd GrabThat
   ./scripts/build-app.sh --install
   ```
   GrabThat is now in /Applications. The build is signed for your own Mac only, so it opens without an Apple developer account.

You can also open `Package.swift` in Xcode and press Run.

## Keeping it working

Sites change how they serve video all the time. If downloads start failing, open **Settings > Engine > Update yt-dlp** (or run `brew upgrade yt-dlp`) before anything else.

## Notes

- Sites protected with DRM (Netflix, Disney+, Spotify and the like) can't be downloaded. 4K Video Downloader can't do those either.
- Downloading often goes against a site's terms of service, and copyright still applies. Keep downloads for your own personal use.

## Layout

```
Sources/GrabThat/
  App/        App entry point
  Engine/     Finding the tools, running processes, yt-dlp arguments, the queue
  Models/     Download options, settings, link info, a single download
  Views/      Main window, options sheet, queue rows, settings
scripts/build-app.sh   Builds and signs GrabThat.app
```

## Getting a ready-made GrabThat.app

Every push builds the app on a GitHub Mac runner. Open the repo's **Actions** tab, pick the latest "Build GrabThat.app" run, and download **GrabThat-app**. Unzip it and drag GrabThat.app to Applications.

The first time you open it, macOS will say it can't check the app for malware, because it isn't notarized by Apple. Go to **System Settings > Privacy & Security**, scroll down, and click **Open Anyway**. You only need to do this once.
