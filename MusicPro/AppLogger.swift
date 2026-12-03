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

    /// Hop den tien trinh (ban 1.0.5): file dau vet con song, bi ghi de
    /// moi 5 giay. Phien truoc ma bi giet luc o nen thi lan mo app sau se
    /// doc lai dong cuoi cua file nay vao log chinh (xem runBlackBoxLaunchCheck).
    let aliveFileURL: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("MusicPro-alive.txt")

    /// PlayerManager gan closure nay de dong dau vet ghi kem trang thai
    /// phat (dang phat hay khong, che do video hay nhac).
    var aliveStateProvider: (() -> String)?

    private var aliveTimer: Timer?
    private var blackBoxChecked = false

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
            // Ban 1.0.5: app tu doc khai bao phat nen trong CHINH ban cai
            // dang chay va ghi vao log - ban build thieu UIBackgroundModes
            // thi dong nay lo ra ngay, khoi phai doan.
            let modes = Bundle.main.infoDictionary?["UIBackgroundModes"] as? [String]
            let modesText = modes?.joined(separator: ",") ?? "KHÔNG CÓ"
            self.appendLine("KIỂM TRA BẢN CÀI: UIBackgroundModes=\(modesText) | bundle=\(Bundle.main.bundlePath)")
            self.runBlackBoxLaunchCheck()
        }
    }

    // MARK: - Hộp đen tiến trình (1.0.5)

    /// Chay 1 lan moi tien trinh, ngay khi mo app: neu file dau vet cua
    /// phien truoc con ton tai thi ghi dong cuoi cua no vao log chinh
    /// (phien truoc con song toi luc nao, o trang thai gi), roi bat timer
    /// ghi dau vet moi 5 giay cho phien nay.
    private func runBlackBoxLaunchCheck() {
        guard !blackBoxChecked else { return }
        blackBoxChecked = true
        if let previous = try? String(contentsOf: aliveFileURL, encoding: .utf8) {
            let trimmed = previous.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                appendLine("HỘP ĐEN: phiên trước còn sống tới \(trimmed)")
            }
        }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.aliveTimer == nil else { return }
            let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
                self?.writeAliveBreadcrumb()
            }
            RunLoop.main.add(timer, forMode: .common)
            self.aliveTimer = timer
            self.writeAliveBreadcrumb()
        }
    }

    /// Ghi de file dau vet: thoi gian + trang thai app (foreground /
    /// background) + trang thai phat do PlayerManager cung cap. Ghi kieu
    /// atomic, chuoi ngan - an toan ke ca khi tien trinh sap bi giet.
    private func writeAliveBreadcrumb() {
        let state: String
        switch UIApplication.shared.applicationState {
        case .active: state = "foreground"
        case .background: state = "background"
        case .inactive: state = "inactive"
        @unknown default: state = "?"
        }
        let extra = aliveStateProvider?() ?? ""
        let line = "\(timestamp()) | app=\(state)" + (extra.isEmpty ? "" : " | \(extra)")
        try? line.write(to: aliveFileURL, atomically: true, encoding: .utf8)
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
