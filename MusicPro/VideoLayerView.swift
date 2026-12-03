import SwiftUI
import AVFoundation
import UIKit

/// Lop hien thi video dung AVPlayerLayer lam BACKING LAYER cua view
/// (override layerClass) - kieu gan chac nhat, thay ban 1.0.2 gan layer
/// lam sublayer thu cong (tren may that item phat that nhung khong len
/// hinh). AVPlayerLayer con cho phep gan thang
/// AVPictureInPictureController va thao player khi app ra nen de phat
/// tieng tiep (VideoPlayer cua SwiftUI tu dung player khi ra nen).
struct VideoLayerView: UIViewRepresentable {
    let player: AVPlayer
    /// Bao lai layer that cho PlayerManager (giu lai de gan PiP + thao/gan
    /// khi ra/vao nen). Goi moi lan make/update nhung phia nhan tu loc
    /// trung theo identity cua layer.
    let onLayerReady: (AVPlayerLayer) -> Void

    func makeUIView(context: Context) -> PlayerLayerBackingView {
        let view = PlayerLayerBackingView()
        view.backgroundColor = UIColor.black
        if let layer = view.playerLayer {
            layer.player = player
            layer.videoGravity = .resizeAspect
            onLayerReady(layer)
        }
        return view
    }

    func updateUIView(_ uiView: PlayerLayerBackingView, context: Context) {
        if let layer = uiView.playerLayer {
            if layer.player !== player {
                layer.player = player
            }
            layer.videoGravity = .resizeAspect
            onLayerReady(layer)
        }
    }
}

/// View ma chinh layer cua no LA AVPlayerLayer (backing layer).
final class PlayerLayerBackingView: UIView {
    override class var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer? {
        layer as? AVPlayerLayer
    }
}
