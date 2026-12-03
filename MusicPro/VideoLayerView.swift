import SwiftUI
import AVFoundation
import AVKit
import UIKit

/// Khung video chinh chu cua Apple: AVPlayerViewController boc trong
/// UIViewControllerRepresentable. Ban 1.0.4 thay han lop AVPlayerLayer tu
/// dung (1.0.2 sublayer / 1.0.3 backing layer) vi tren may that item phat
/// that, layer bao dung het ma hinh khong len, kem theo co che thao/gan
/// layer khi ra nen ban lac (log 1.0.3 thay thao ma khong gan lai).
/// AVPlayerViewController tu quan ly layer hien thi + PiP cua no:
/// nut PiP co san trong bo dieu khien goc, tu thu nho khi vuot ve Home.
struct VideoPlayerControllerView: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.videoGravity = .resizeAspect
        controller.delegate = context.coordinator
        if #available(iOS 14.2, *) {
            controller.canStartPictureInPictureAutomaticallyFromInline = true
        }
        context.coordinator.watchReadyForDisplay(of: controller)
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== player {
            uiViewController.player = player
        }
        uiViewController.delegate = context.coordinator
    }

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: Coordinator) {
        coordinator.stopWatching()
    }

    /// Delegate cua AVPlayerViewController: chi ghi log cac moc PiP
    /// (bat dau / da bat / loi / khoi phuc giao dien) vao AppLogger.
    /// Ban 1.0.5: them KVO readyForDisplay cua khung video (dau do phia
    /// giao dien, cap voi "dau do video" trong PlayerManager).
    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        private var readyObservation: NSKeyValueObservation?

        /// Theo doi readyForDisplay cua AVPlayerViewController: khung da
        /// san sang hien hinh that hay chua, ghi log moi lan thay doi
        /// (kem gia tri ngay luc gan de luon co it nhat 1 dong).
        func watchReadyForDisplay(of controller: AVPlayerViewController) {
            readyObservation?.invalidate()
            readyObservation = controller.observe(\.isReadyForDisplay, options: [.initial, .new]) { vc, _ in
                AppLogger.shared.log("khung video: readyForDisplay=\(vc.isReadyForDisplay)")
            }
        }

        func stopWatching() {
            readyObservation?.invalidate()
            readyObservation = nil
        }

        func playerViewControllerWillStartPictureInPicture(_ playerViewController: AVPlayerViewController) {
            AppLogger.shared.log("PiP (AVPlayerViewController): sắp bắt đầu thu nhỏ")
        }

        func playerViewControllerDidStartPictureInPicture(_ playerViewController: AVPlayerViewController) {
            AppLogger.shared.log("PiP (AVPlayerViewController): đã bắt đầu thu nhỏ")
        }

        func playerViewController(_ playerViewController: AVPlayerViewController,
                                  failedToStartPictureInPictureWithError error: Error) {
            let nsError = error as NSError
            AppLogger.shared.log("PiP (AVPlayerViewController): lỗi khởi động \(nsError.domain)/\(nsError.code) \(nsError.localizedDescription)")
        }

        func playerViewController(_ playerViewController: AVPlayerViewController,
                                  restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
            AppLogger.shared.log("PiP (AVPlayerViewController): khôi phục giao diện sau khi dừng PiP")
            completionHandler(true)
        }
    }
}
