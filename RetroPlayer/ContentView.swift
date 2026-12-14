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
    @State private var showingMediaPicker = false
    @State private var showingImportMenu = false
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
                    onMenu: handleMenu,
                    onCenter: {
                        if let song = currentSong {
                            player.play(song: song)
                            withAnimation { page = .nowPlaying }
                        }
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
            player.onFinished = { [weak player, weak library] in
                guard let player, let library else { return }
                let next = (selection + 1) % max(library.songs.count, 1)
                selection = next
                if let song = library.songs[safe: next] { player.play(song: song) }
            }
            // 控制中心/灵动岛的切歌按钮
            player.onNext = { [weak player, weak library] in
                guard let player, let library, !library.songs.isEmpty else { return }
                let next = (selection + 1) % library.songs.count
                selection = next
                player.play(song: library.songs[next])
            }
            player.onPrevious = { [weak player, weak library] in
                guard let player, let library, !library.songs.isEmpty else { return }
                let next = (selection - 1 + library.songs.count) % library.songs.count
                selection = next
                player.play(song: library.songs[next])
            }
        }
        .confirmationDialog("导入音乐", isPresented: $showingImportMenu) {
            Button("从「音乐」App 资料库选择") { showingMediaPicker = true }
            Button("从「文件」App 选择") { showingImporter = true }
            Button("取消", role: .cancel) {}
        } message: {
            Text("从音乐库导入需要先授权访问，歌曲会被复制到本 App 中以便播放。")
        }
        .sheet(isPresented: $showingImporter) {
            MusicImporter { urls in
                Task {
                    let count = await library.importSongs(from: urls)
                    selection = 0
                    let hasLrc = urls.contains { $0.pathExtension.lowercased() == "lrc" }
                    if count > 0 {
                        toast = hasLrc ? "已导入 \(count) 首歌曲和歌词" : "已导入 \(count) 首歌曲"
                    } else if hasLrc {
                        toast = "歌词已保存，请确认有同名歌曲"
                    } else {
                        toast = "没有可导入的音频文件"
                    }
                }
            }
        }
        .sheet(isPresented: $showingMediaPicker) {
            MediaLibraryPicker { urls in
                Task {
                    let count = await library.importFromMediaLibrary(urls: urls)
                    selection = 0
                    toast = count > 0 ? "已从音乐库导入 \(count) 首" : "导入失败，请检查权限"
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
                    showingImportMenu = true
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text("导入音乐")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(Color.blue)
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
                    NowPlayingView(song: currentSong, library: library, progress: player.progress)
                        .frame(height: 250)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 250, maxHeight: 250)

            // 底部信息 + 进度（进度是独立视图，只有它随播放刷新）
            NowPlayingBar(player: player)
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
                                    Group {
                                        if let art = song.artwork {
                                            Image(uiImage: art)
                                                .resizable()
                                                .scaledToFill()
                                        } else {
                                            Image(systemName: "music.note")
                                                .font(.system(size: 16))
                                                .foregroundStyle(.white)
                                                .background(Color(white: 0.55))
                                        }
                                    }
                                    .frame(width: 38, height: 38)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(song.displayTitle)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(i == selection ? .white : .black.opacity(0.9))
                                            .lineLimit(1)
                                        Text(song.displayArtist)
                                            .font(.system(size: 11))
                                            .foregroundStyle(i == selection ? .white.opacity(0.85) : .black.opacity(0.55))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(song.durationText)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(i == selection ? .white.opacity(0.85) : .black.opacity(0.5))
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

    // MARK: - 交互

    private var currentSong: Song? {
        library.songs[safe: selection]
    }

    /// MENU 键：模仿 iPod 的返回逻辑——从子页面返回 Cover Flow，
    /// 在 Cover Flow 时则进入歌曲列表，形成三级循环导航。
    private func handleMenu() {
        withAnimation {
            switch page {
            case .nowPlaying:
                page = .coverFlow
            case .songs:
                page = .coverFlow
            case .coverFlow:
                page = .songs
            }
        }
    }

    private func step(_ delta: Int) {
        guard !library.songs.isEmpty else { return }
        let next = (selection + delta + library.songs.count) % library.songs.count
        selection = next
        if page == .nowPlaying || player.currentSong != nil {
            player.play(song: library.songs[next])
        }
    }

    /// Click Wheel 外圈滑动：正在播放页调音量；其余页面移动选中封面。
    /// 返回值用于让 ClickWheelView 显示不同反馈。
    private func scroll(_ steps: Int) {
        guard !library.songs.isEmpty else { return }
        if page == .nowPlaying {
            let newVolume = max(0, min(1, player.volume + Float(steps) * 0.05))
            player.volume = newVolume
            toast = "音量 \(Int(player.volume * 100))%"
        } else {
            // 外圈顺时针向下滚动：selection 递增
            let next = max(0, min(library.songs.count - 1, selection + steps))
            if next != selection {
                selection = next
                toast = library.songs[safe: next]?.displayTitle
            }
        }
    }
}

// MARK: - 正在播放页（含歌词，独立订阅 progress）

private struct NowPlayingView: View {
    let song: Song?
    @ObservedObject var library: MusicLibrary
    @ObservedObject var progress: PlaybackProgress

    var body: some View {
        Group {
            if let song {
                // 上下布局：封面在上、歌名居中、歌词在下
                VStack(spacing: 6) {
                    // 封面
                    VStack {
                        if let art = song.artwork {
                            Image(uiImage: art)
                                .resizable()
                                .scaledToFill()
                        } else {
                            ZStack {
                                LinearGradient(colors: [Color(white: 0.6), Color(white: 0.42)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
                                Image(systemName: "music.note")
                                    .font(.system(size: 34))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                        }
                    }
                    .frame(width: 100, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .shadow(color: .black.opacity(0.28), radius: 6, y: 3)

                    // 歌名/歌手
                    VStack(spacing: 1) {
                        Text(song.displayTitle)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.black)
                            .lineLimit(1)
                        Text(song.displayArtist)
                            .font(.system(size: 11))
                            .foregroundStyle(.black.opacity(0.6))
                            .lineLimit(1)
                    }

                    // 歌词（占满剩余高度）
                    LyricsView(song: song, library: library, progress: progress)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "play.circle").font(.system(size: 50)).foregroundStyle(.black.opacity(0.3))
                    Text("没有正在播放的歌曲").font(.subheadline).foregroundStyle(.black.opacity(0.6))
                }
            }
        }
    }
}

private struct LyricsView: View {
    let song: Song
    @ObservedObject var library: MusicLibrary
    @ObservedObject var progress: PlaybackProgress

    @State private var isDownloading = false
    @State private var statusMessage: String?

    private var lines: [LyricLine] { song.lyrics }

    private var currentIndex: Int? {
        LyricsParser.index(at: progress.currentTime, in: lines)
    }

    var body: some View {
        ZStack {
            if lines.isEmpty {
                VStack(spacing: 5) {
                    if isDownloading {
                        ProgressView().scaleEffect(0.7)
                        Text("正在联网匹配歌词…").font(.system(size: 11)).foregroundStyle(.black.opacity(0.6))
                    } else {
                        Image(systemName: "text.bubble").font(.system(size: 20)).foregroundStyle(.black.opacity(0.35))
                        Text(statusMessage ?? "暂无歌词")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.black.opacity(0.6))
                        Button {
                            Task { await fetchLyrics() }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.down.circle")
                                Text("自动匹配歌词")
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.blue)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onAppear { statusMessage = nil }
            } else if let idx = currentIndex {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(Array(lines.enumerated()), id: \.element.id) { i, line in
                                Text(line.text)
                                    .font(.system(size: i == idx ? 15 : 12, weight: i == idx ? .bold : .medium))
                                    .foregroundStyle(i == idx ? .blue : .black.opacity(i < idx ? 0.45 : 0.75))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .id(i)
                            }
                        }
                        .padding(.vertical, 30)
                    }
                    .mask(
                        LinearGradient(colors: [.clear, .black, .black, .clear],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .onChange(of: idx) { newIdx in
                        withAnimation(.easeInOut(duration: 0.25)) {
                            proxy.scrollTo(newIdx, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private func fetchLyrics() async {
        isDownloading = true
        statusMessage = nil
        let error = await library.downloadLyrics(for: song)
        isDownloading = false
        if let error {
            statusMessage = error
        }
    }
}

// MARK: - 进度条（独立订阅 progress，避免整页重绘）

private struct NowPlayingBar: View {
    @ObservedObject var player: AudioPlayer
    @ObservedObject var progress: PlaybackProgress

    init(player: AudioPlayer) {
        self.player = player
        self.progress = player.progress
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(player.currentSong?.displayTitle ?? "未在播放 · 点封面或播放键开始")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.85))
                    .lineLimit(1)
                Spacer()
                HStack(spacing: 12) {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.black.opacity(0.75))
                    Text(progress.currentText == "0:00" ? progress.durationText : progress.currentText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.black.opacity(0.7))
                        .monospacedDigit()
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.12)).frame(height: 5)
                    Capsule().fill(Color.blue).frame(width: max(0, geo.size.width * progress.fraction), height: 5)
                }
                .contentShape(Rectangle())
                .onTapGesture { location in
                    guard progress.duration > 0 else { return }
                    player.seek(to: Double(location.x / geo.size.width) * progress.duration)
                }
            }
            .frame(height: 5)
        }
    }
}

// MARK: - 文件导入

private struct MusicImporter: UIViewControllerRepresentable {
    let onImport: ([URL]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLoad: onImport) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // 同时允许音频和文本（.lrc 属于纯文本），用户可以一次勾选 mp3 + lrc
        let types: [UTType] = [.audio, .mp3, .mpeg4Audio, .wav, .aiff, .plainText, .text]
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
