# RetroPlayer — iPod Classic 风格音乐播放器

一个用 **SwiftUI + AVFoundation** 从零实现的 iPod Classic 风格本地音乐播放器，界面和交互复刻经典 iPod：圆形 Click Wheel、Cover Flow 封面滚动、3D 翻转动画。完全免费、开源、无广告。

## 功能特性

- 🎡 **经典 Click Wheel**：外圈圆周滑动切歌/调音量，MENU 键三级导航，中间播放/暂停，带震动反馈
- 🎞 **Cover Flow**：3D 翻转封面墙，缩略图缓存保证流畅
- 🎵 **本地播放**：AVFoundation 播放 mp3 / m4a / aac / wav / aiff 等格式
- 📥 **双入口导入**：从系统「音乐」App 资料库选择，或从「文件」App 导入
- 📀 **封面显示**：读取音频内嵌封面，无封面时生成彩色渐变占位图
- 🎤 **同步歌词**：读取 .lrc 文件/内嵌歌词，一键联网从 LRCLIB 自动匹配歌词并缓存
- 🌙 **后台播放**：激活音频会话，锁屏/灵动岛媒体信息，控制中心遥控（播放/暂停/切歌）
- 🎨 **自定义图标**：iPod 风格 App 图标

## 技术要点

| 模块 | 实现 |
|---|---|
| 界面 | SwiftUI，`rotation3DEffect` 做 Cover Flow，`DragGesture` + `atan2` 算 Click Wheel 角度 |
| 播放 | `AVPlayer` + `AVPlayerItem`，`AVURLAsset.load` 读取元数据 |
| 后台 | `AVAudioSession(.playback)` + `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` |
| 音乐库 | `MPMediaPickerController` 读取系统音乐库，`AVAssetExportSession` 转存到沙盒 |
| 歌词 | LRC 正则解析（多时间戳/分钟秒/百分秒），LRCLIB 公开 API 匹配 |
| 性能 | 高频进度隔离到独立 `PlaybackProgress`，缩略图预缓存，拖拽状态不触发整页重绘 |

## 构建与运行

1. 用 Xcode 16 打开 `RetroPlayer.xcodeproj`
2. 选择模拟器或你的 iPhone，`Cmd + R` 运行
3. 部署目标 iOS 16.0+

> 真机运行：在 Xcode 里选 TARGETS → Signing & Capabilities，勾选「Automatically manage signing」并选择你自己的 Apple ID（Personal Team）。免费签名安装的应用 7 天后需重新用 Xcode 运行续期。

## 导入音乐

- **方式一（推荐）**：点左上角「+ 导入音乐」→「从音乐 App 资料库选择」→ 勾选歌曲
- **方式二**：点「+ 导入音乐」→「从文件 App 选择」
- **歌词**：点正在播放页的「自动匹配歌词」联网获取；或把同名 `.lrc` 文件与歌曲放在一起（如 `凄美地.mp3` 对应 `凄美地.lrc`）

## 项目结构

```
RetroPlayer/
├── RetroPlayerApp.swift
├── ContentView.swift              # 主界面 + 导航 + 文件/音乐库导入
├── Audio/
│   ├── AudioPlayer.swift          # 播放引擎 + 后台 + 遥控
│   └── PlaybackProgress.swift     # 高频进度隔离
├── Models/
│   ├── Song.swift                 # 歌曲模型
│   ├── MusicLibrary.swift         # 扫描/导入/歌词缓存
│   ├── LyricsParser.swift         # LRC 解析/序列化
│   └── LyricsDownloader.swift     # LRCLIB 联网匹配
└── Views/
    ├── ClickWheelView.swift       # Click Wheel
    ├── CoverFlowView.swift        # Cover Flow
    └── MediaLibraryPicker.swift   # 系统音乐库选择器
```

## License

MIT — 自由使用、修改、学习。
