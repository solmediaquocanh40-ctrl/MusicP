import SwiftUI
import AVFoundation
import UIKit

/// Lop hien thi video dung AVPlayerLayer (thay VideoPlayer cua SwiftUI).
/// VideoPlayer tu dung player khi app ra nen va khong cho gan PiP;
/// AVPlayerLayer cua PlayerManager thi phat nen giu nguyen va
/// AVPictureInPictureController gan thang vao duoc.
struct VideoLayerView: UIViewRepresentable {
    let layer: AVPlayerLayer

    func makeUIView(context: Context) -> PlayerLayerContainerView {
        let view = PlayerLayerContainerView()
        view.backgroundColor = UIColor.black
        view.playerLayer = layer
        return view
    }

    func updateUIView(_ uiView: PlayerLayerContainerView, context: Context) {
        if uiView.playerLayer !== layer {
            uiView.playerLayer = layer
        }
    }
}

/// View chua AVPlayerLayer lam sublayer, tu resize theo khung khi layout.
final class PlayerLayerContainerView: UIView {
    var playerLayer: AVPlayerLayer? {
        didSet {
            oldValue?.removeFromSuperlayer()
            if let playerLayer = playerLayer {
                layer.addSublayer(playerLayer)
                playerLayer.frame = bounds
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = bounds
    }
}
