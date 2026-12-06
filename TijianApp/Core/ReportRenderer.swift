import Foundation
import UIKit
import AVFoundation
import CryptoKit

enum ReportRenderError: Error { case emptyReport }

/// Renders the doctor's report into one long image and several short images.
/// Short images are produced by slicing the *source sections* (not by
/// cropping the long image), so a section is never cut in half.
final class ReportRenderer {

    static let shared = ReportRenderer()
    private let crypto = CryptoManager.shared
    private let storage = StorageManager.shared

    private let width: CGFloat = 1242
    private let pad: CGFloat = 72
    private let sectionGap: CGFloat = 48

    func render(report: ExamReport, session: ExamSession, albumID: String) throws -> ExamReport {
        guard let key = try crypto.albumKey(for: albumID) else { throw ReportRenderError.emptyReport }

        let sections = buildSections(report: report, session: session, albumID: albumID, key: key)
        guard !sections.isEmpty else { throw ReportRenderError.emptyReport }

        var totalHeight: CGFloat = 320
        for s in sections { totalHeight += s.image.size.height + sectionGap }
        totalHeight += 160

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let long = UIGraphicsImageRenderer(size: CGSize(width: width, height: totalHeight), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: totalHeight))
            drawHeader(ctx: ctx, report: report, session: session, width: width)

            var y: CGFloat = 320
            for s in sections {
                s.image.draw(at: CGPoint(x: pad, y: y))
                y += s.image.size.height + sectionGap
            }
            drawFooter(ctx: ctx, width: width, y: totalHeight - 120)
        }

        let longID = "reportlong-\(report.id)"
        let longName = "\(longID).enc"
        guard let longData = long.jpegData(compressionQuality: 0.92) else { throw ReportRenderError.emptyReport }
        try crypto.seal(longData, using: key).write(to: storage.mediaURL(for: longName), options: .atomic)
        let longAsset = MediaAsset(
            id: longID, albumID: albumID, kind: .reportLong,
            encryptedFileName: longName, thumbFileName: nil, duration: nil,
            createdAt: Date(), checkItemID: nil, stepIndex: 0, segmentIndex: 0, caption: "报告长图"
        )
        try storage.saveCodable(longAsset, as: "asset.\(longID)", albumID: albumID)

        var shortIDs: [String] = []
        for (i, s) in sections.enumerated() {
            let sid = "reportshort-\(report.id)-\(i)"
            let sname = "\(sid).enc"
            guard let d = s.image.jpegData(compressionQuality: 0.9) else { continue }
            try crypto.seal(d, using: key).write(to: storage.mediaURL(for: sname), options: .atomic)
            let a = MediaAsset(
                id: sid, albumID: albumID, kind: .reportShort,
                encryptedFileName: sname, thumbFileName: nil, duration: nil,
                createdAt: Date(), checkItemID: s.itemID, stepIndex: i, segmentIndex: i,
                caption: s.title
            )
            try storage.saveCodable(a, as: "asset.\(sid)", albumID: albumID)
            shortIDs.append(sid)
        }

        var result = report
        result.longImageID = longAsset.id
        result.shortImageIDs = shortIDs
        return result
    }

    // MARK: - Sections

    private struct Section {
        let image: UIImage
        let title: String
        let itemID: String
    }

    private func buildSections(
        report: ExamReport, session: ExamSession, albumID: String, key: SymmetricKey
    ) -> [Section] {
        var sections: [Section] = []

        // Identity section: face photo + one frame from dressed video + one
        // frame from the nude verification video, placed side by side.
        var identityFrames: [UIImage] = []
        if let info = session.personalInfo {
            if let id = info.facePhotoID, let a = loadAsset(id: id, albumID: albumID),
               let d = try? crypto.open(Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key),
               let img = UIImage(data: d) { identityFrames.append(img) }
            for vid in [info.dressedVideoID, info.verificationVideoID].compactMap({ $0 }) {
                if let frame = frameFrom(videoID: vid, albumID: albumID, key: key) {
                    identityFrames.append(frame)
                }
            }
        }
        if !identityFrames.isEmpty {
            sections.append(Section(
                image: renderIdentity(frames: identityFrames, info: session.personalInfo),
                title: "身份核验", itemID: "identity"
            ))
        }

        for entry in report.entries {
            var frames: [UIImage] = []
            for fid in entry.frameAssetIDs {
                guard let a = loadAsset(id: fid, albumID: albumID) else { continue }
                if a.kind == .photo {
                    if let d = try? crypto.open(
                        Data(contentsOf: storage.mediaURL(for: a.encryptedFileName)), using: key
                    ), let img = UIImage(data: d) { frames.append(img) }
                } else if let img = frameFrom(videoID: fid, albumID: albumID, key: key) {
                    frames.append(img)
                }
            }
            sections.append(Section(
                image: renderEntry(entry: entry, frames: frames),
                title: entry.itemName, itemID: entry.checkItemID
            ))
        }
        return sections
    }

    private func loadAsset(id: String, albumID: String) -> MediaAsset? {
        try? StorageManager.shared.loadCodable(MediaAsset.self, name: "asset.\(id)", albumID: albumID)
    }

    private func frameFrom(videoID: String, albumID: String, key: SymmetricKey) -> UIImage? {
        guard let a = loadAsset(id: videoID, albumID: albumID), a.kind == .video else { return nil }
        let plain = storage.tempURL(for: "frame-\(UUID().uuidString).mp4")
        do {
            try crypto.decryptFile(
                at: storage.mediaURL(for: a.encryptedFileName), to: plain, key: key
            )
            let asset = AVAsset(url: plain)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 480, height: 480)
            let t = CMTime(seconds: min(2, asset.duration.seconds), preferredTimescale: 600)
            let cg = try gen.copyCGImage(at: t, actualTime: nil)
            crypto.secureWipe(plain)
            return UIImage(cgImage: cg)
        } catch {
            crypto.secureWipe(plain)
            return nil
        }
    }

    // MARK: - Drawing

    private func drawHeader(ctx: UIGraphicsImageRendererContext, report: ExamReport, session: ExamSession, width: CGFloat) {
        UIColor(white: 0.07, alpha: 1).setFill()
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: 280))
        "体检报告".draw(at: CGPoint(x: pad, y: 70), withAttributes: [
            .font: UIFont.boldSystemFont(ofSize: 64), .foregroundColor: UIColor.white
        ])
        let f = DateFormatter(); f.dateFormat = "yyyy年MM月dd日 HH:mm"
        "检查时间：\(f.string(from: session.startTime))".draw(at: CGPoint(x: pad, y: 160), withAttributes: [
            .font: UIFont.systemFont(ofSize: 30), .foregroundColor: UIColor.white.withAlphaComponent(0.8)
        ])
        "报告编号：\(report.id.prefix(12))".draw(at: CGPoint(x: pad, y: 210), withAttributes: [
            .font: UIFont.systemFont(ofSize: 26), .foregroundColor: UIColor.white.withAlphaComponent(0.7)
        ])
    }

    private func drawFooter(ctx: UIGraphicsImageRendererContext, width: CGFloat, y: CGFloat) {
        "本报告由本机生成 · 数据加密存储 · 不构成医疗诊断".draw(
            at: CGPoint(x: pad, y: y), withAttributes: [
                .font: UIFont.systemFont(ofSize: 24), .foregroundColor: UIColor.gray
            ]
        )
    }

    private func renderIdentity(frames: [UIImage], info: PersonalInfo?) -> UIImage {
        let h: CGFloat = 460
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width - pad * 2, height: h))
        return renderer.image { ctx in
            UIColor(white: 0.96, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width - pad * 2, height: h))
            "身份核验影像".draw(at: CGPoint(x: 32, y: 24), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 34)
            ])
            if let info {
                "姓名：\(info.fullName)   性别：\(info.gender)   证件：\(info.idNumber)".draw(
                    at: CGPoint(x: 32, y: 74), withAttributes: [.font: UIFont.systemFont(ofSize: 26)]
                )
            }
            let labels = ["正脸照", "穿着展示", "真人核验"]
            let imgW: CGFloat = 260
            let gap: CGFloat = (width - pad * 2 - 64 - imgW * 3) / 2
            for (i, img) in frames.prefix(3).enumerated() {
                let x: CGFloat = 32 + CGFloat(i) * (imgW + gap)
                let rect = CGRect(x: x, y: 120, width: imgW, height: 300)
                img.draw(in: rect)
                labels[i].draw(at: CGPoint(x: x, y: 430), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 22), .foregroundColor: UIColor.darkGray
                ])
            }
        }
    }

    private func renderEntry(entry: ReportEntry, frames: [UIImage]) -> UIImage {
        let textH: CGFloat = 260
        let imgH: CGFloat = frames.isEmpty ? 0 : 340
        let total = textH + imgH + 40
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width - pad * 2, height: total))
        return renderer.image { ctx in
            UIColor(white: 0.98, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width - pad * 2, height: total))
            entry.itemName.draw(at: CGPoint(x: 32, y: 24), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 36)
            ])
            wrapText("检查情况：\(entry.findings)", at: CGPoint(x: 32, y: 80), width: width - pad * 2 - 64, font: .systemFont(ofSize: 26))
            wrapText("处理建议：\(entry.recommendation)", at: CGPoint(x: 32, y: 150), width: width - pad * 2 - 64, font: .systemFont(ofSize: 26))

            let imgW: CGFloat = 280
            let gap: CGFloat = 20
            for (i, img) in frames.prefix(3).enumerated() {
                let x: CGFloat = 32 + CGFloat(i) * (imgW + gap)
                img.draw(in: CGRect(x: x, y: textH, width: imgW, height: imgH - 20))
            }
        }
    }

    private func wrapText(_ text: String, at point: CGPoint, width: CGFloat, font: UIFont) {
        var y = point.y
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.darkText]
        for line in text.split(separator: "\n") {
            var current = ""
            for ch in line {
                let test = current + String(ch)
                if test.size(withAttributes: attrs).width > width, !current.isEmpty {
                    current.draw(at: CGPoint(x: point.x, y: y), withAttributes: attrs)
                    y += font.lineHeight + 6
                    current = String(ch)
                } else { current = test }
            }
            if !current.isEmpty {
                current.draw(at: CGPoint(x: point.x, y: y), withAttributes: attrs)
                y += font.lineHeight + 6
            }
        }
    }
}
