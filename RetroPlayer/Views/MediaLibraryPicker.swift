//
//  MediaLibraryPicker.swift
//  RetroPlayer
//
//  用 Apple 官方 MPMediaPickerController 直接读取系统「音乐」App 的资料库，
//  让用户勾选歌曲，返回这些歌曲的本地 URL（通过 export 到 App 沙盒后再播放）。
//

import SwiftUI
import MediaPlayer

struct MediaLibraryPicker: UIViewControllerRepresentable {
    let onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> MPMediaPickerController {
        let picker = MPMediaPickerController(mediaTypes: .music)
        picker.allowsPickingMultipleItems = true
        picker.prompt = "选择要导入的歌曲"
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: MPMediaPickerController, context: Context) {}

    final class Coordinator: NSObject, MPMediaPickerControllerDelegate {
        let onPick: ([URL]) -> Void

        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }

        func mediaPicker(_ mediaPicker: MPMediaPickerController,
                         didPickMediaItems mediaItemCollection: MPMediaItemCollection) {
            var urls: [URL] = []
            for item in mediaItemCollection.items {
                guard let url = item.assetURL else { continue }
                urls.append(url)
            }
            onPick(urls)
            mediaPicker.dismiss(animated: true)
        }

        func mediaPickerDidCancel(_ mediaPicker: MPMediaPickerController) {
            mediaPicker.dismiss(animated: true)
        }
    }
}
