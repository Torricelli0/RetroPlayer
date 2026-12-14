//
//  ContentView.swift
//  RetroPlayer
//
//  iPod Classic 风格主界面：状态区 + Cover Flow + Now Playing + Click Wheel。
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var library = MusicLibrary()
    @StateObject private var player = AudioPlayer()

    @State private var selection = 0
    @State private var page: Page = .coverFlow
    @State private var showingImporter = false
    @State private var toast: String?

    enum Page: String {
        case coverFlow = "Cover Flow"
        case songs = "歌曲"
        case nowPlaying = "正在播放"
    }

    var body: some View {
        ZStack {
            // iPod 经典银灰拉丝背景
            LinearGradient(
                colors: [Color(white: 0.96), Color(white: 0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                displayArea
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                Spacer(minLength: 4)

                ClickWheelView(
                    onMenu: { withAnimation { page = .coverFlow } },
                    onCenter: {
                        if let song = currentSong { player.play(song: song) }
                    },
                    onPrevious: { step(-1) },
                    onNext: { step(1) },
                    onScroll: { steps in scroll(steps) }
                )
                .frame(width: min(UIScreen.main.bounds.width - 40, 330))
                .padding(.bottom, 14)
            }
        }
        .task {
            await library.loadLocalSongs()
            player.onFinished = { [weak player] in
                guard let player else { return }
                let next = (selection + 1) % max(library.songs.count, 1)
                selection = next
                if let song = library.songs[safe: next] { player.play(song: song) }
            }
        }
        .sheet(isPresented: $showingImporter) {
            MusicImporter { urls in
                Task {
                    await library.importSongs(from: urls)
                    selection = 0
                }
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.caption)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.75), in: Capsule())
                    .foregroundStyle(.white)
                    .padding(.top, 8)
                    .transition(.opacity)
                    .onAppear {
                        Task {
                            try? await Task.sleep(for: .seconds(1.6))
                            withAnimation { self.toast = nil }
                        }
                    }
            }
        }
    }

    // MARK: - 上方显示区

    private var displayArea: some View {
        VStack(spacing: 8) {
            // 顶栏
            HStack {
                Button {
                    showingImporter = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black.opacity(0.7))
                }
                Spacer()
                Text(page.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.55))
                Spacer()
                if library.isLoading {
                    ProgressView().scaleEffect(0.7)
                } else {
                    Text("\(library.songs.count) 首")
                        .font(.system(size: 12))
                        .foregroundStyle(.black.opacity(0.45))
                }
            }
            .frame(height: 24)

            // 内容区（固定比例，保持 iPod 屏幕感）
            ZStack {
                switch page {
                case .coverFlow:
                    CoverFlowView(
                        songs: library.songs,
                        selection: $selection,
                        onSelect: { song in player.play(song: song) }
                    )
                    .frame(height: 210)

                case .songs:
                    songListView
                        .frame(height: 250)

                case .nowPlaying:
                    nowPlayingView
                        .frame(height: 250)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 250, maxHeight: 250)

            // 底部信息 + 进度
            nowPlayingBar
        }
        .padding(12)
        .background(
            LinearGradient(colors: [Color(white: 0.99), Color(white: 0.94)], startPoint: .top, endPoint: .bottom)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(white: 0.72), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
    }

    private var songListView: some View {
        Group {
            if library.songs.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list").font(.system(size: 40)).foregroundStyle(.gray)
                    Text("还没有歌曲").font(.headline)
                    Text("点左上角 + 从「文件」App 导入本地音乐").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(library.songs.indices, id: \.self) { i in
                            let song = library.songs[i]
                            Button {
                                selection = i
                                player.play(song: song)
                            } label: {
                                HStack {
                                    Image(uiImage: song.artwork ?? UIImage())
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 38, height: 38)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                        .background(Color.gray.opacity(0.2))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(song.displayTitle).font(.system(size: 14, weight: .medium)).lineLimit(1)
                                        Text(song.displayArtist).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(song.durationText).font(.system(size: 11)).foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 4)
                                .background(i == selection ? Color.blue.opacity(0.18) : .clear)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var nowPlayingView: some View {
        Group {
            if let song = currentSong {
                VStack(spacing: 12) {
                    if let art = song.artwork {
                        Image(uiImage: art)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 150, height: 150)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .shadow(radius: 6)
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: 80))
                            .foregroundStyle(.gray)
                            .frame(width: 150, height: 150)
                            .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                    }
                    VStack(spacing: 2) {
                        Text(song.displayTitle).font(.system(size: 17, weight: .semibold))
                        Text(song.displayArtist).font(.system(size: 13)).foregroundStyle(.secondary)
                        Text(song.displayAlbum).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "play.circle").font(.system(size: 50)).foregroundStyle(.gray)
                    Text("没有正在播放的歌曲").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var nowPlayingBar: some View {
        VStack(spacing: 6) {
            HStack {
                Text(player.currentSong?.displayTitle ?? "未在播放 · 点封面或播放键开始")
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 12) {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13))
                    Text(player.currentSong?.durationText ?? "0:00")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            // 进度条（点击拖动）
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.12)).frame(height: 5)
                    Capsule().fill(Color.blue).frame(width: max(0, geo.size.width * player.progress), height: 5)
                }
                .contentShape(Rectangle())
                .onTapGesture { location in
                    guard player.duration > 0 else { return }
                    player.seek(to: Double(location.x / geo.size.width) * player.duration)
                }
            }
            .frame(height: 5)
        }
    }

    // MARK: - 交互

    private var currentSong: Song? {
        library.songs[safe: selection]
    }

    private func step(_ delta: Int) {
        guard !library.songs.isEmpty else { return }
        let next = (selection + delta + library.songs.count) % library.songs.count
        selection = next
        if page == .nowPlaying || player.currentSong != nil {
            player.play(song: library.songs[next])
        }
    }

    /// Click Wheel 外圈滑动：主界面切歌；正在播放时调音量。
    private func scroll(_ steps: Int) {
        guard !library.songs.isEmpty else { return }
        if page == .nowPlaying {
            let newVolume = max(0, min(1, player.volume + Float(steps) * 0.05))
            player.volume = newVolume
        } else {
            let next = max(0, min(library.songs.count - 1, selection - steps))
            if next != selection {
                selection = next
                toast = library.songs[safe: next]?.displayTitle
            }
        }
    }
}

// MARK: - 文件导入

private struct MusicImporter: UIViewControllerRepresentable {
    let onImport: ([URL]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLoad: onImport) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType] = [.audio, .mp3, .mpeg4Audio, .wav, .aiff]
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onImport: ([URL]) -> Void
        init(onLoad: @escaping ([URL]) -> Void) { onImport = onLoad }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onImport(urls)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
