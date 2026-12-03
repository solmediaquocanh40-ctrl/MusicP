import Foundation
import UIKit

/// File log cua app: Documents/MusicPro.log (toi da ~1MB, tu cat cuon).
/// Ghi: phien lam viec, tim kiem, tung lan lay link phat (client nao,
/// trang thai phat duoc hay ly do bi chan, bao nhieu dinh dang co link),
/// loi AVPlayer, che do phat nen. Xem/gui/xoa o tab Them > Nhat ky.
final class AppLogger {
    static let shared = AppLogger()

    let fileURL: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("MusicPro.log")

    private let queue = DispatchQueue(label: "musicpro.applog")
    private var started = false

    private init() {}

    func startSession() {
        queue.async { [weak self] in
            guard let self = self, !self.started else { return }
            self.started = true
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
            let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
            var systemInfo = utsname()
            uname(&systemInfo)
            let machine = withUnsafePointer(to: &systemInfo.machine) {
                $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(validatingUTF8: $0) ?? "?" }
            }
            let os = UIDevice.current.systemVersion
            self.appendLine("=== MusicPro \(version) (\(build)) | iOS \(os) | máy \(machine) | \(self.timestamp()) ===")
        }
    }

    func log(_ message: String) {
        queue.async { [weak self] in
            self?.appendLine("[\(self?.clockTime() ?? "")] \(message)")
        }
    }

    private func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: Date())
    }

    private func clockTime() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: Date())
    }

    private func appendLine(_ line: String) {
        let text = line + "\n"
        guard let data = text.data(using: .utf8) else { return }
        // Cat cuon: file qua 1MB thi giu lai 300KB cuoi
        if let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
           let size = attributes[.size] as? Int, size > 1_000_000,
           let existing = try? Data(contentsOf: fileURL) {
            let tail = existing.suffix(300_000)
            var fresh = Data("=== (log đã cắt bớt phần cũ) ===\n".utf8)
            fresh.append(tail)
            try? fresh.write(to: fileURL, options: [.atomic])
        }
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            handle.seekToEndOfFile()
            handle.write(data)
            handle.closeFile()
        } else {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }

    func readLog() -> String {
        (try? String(contentsOf: fileURL, encoding: .utf8)) ?? "(chưa có log)"
    }

    func clear() {
        queue.async { [weak self] in
            guard let self = self else { return }
            try? FileManager.default.removeItem(at: self.fileURL)
            self.started = false
            self.startSession()
        }
    }
}
