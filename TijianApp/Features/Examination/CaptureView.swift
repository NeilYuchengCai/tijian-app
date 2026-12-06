import SwiftUI
import AVFoundation
import UIKit

struct CameraLayer: UIViewRepresentable {
    let session: VideoCaptureSession

    final class HostView: UIView {
        weak var session: VideoCaptureSession?
        private var attached: AVCaptureVideoPreviewLayer?
        private var link: CADisplayLink?

        override func layoutSubviews() {
            super.layoutSubviews()
            attach(); attached?.frame = bounds
        }

        func attach() {
            guard attached == nil, let layer = session?.previewLayer else { return }
            layer.frame = bounds
            self.layer.insertSublayer(layer, at: 0)
            attached = layer
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil {
                attach()
                link = CADisplayLink(target: self, selector: #selector(tick))
                link?.add(to: .main, forMode: .common)
            } else {
                link?.invalidate(); link = nil
            }
        }

        @objc private func tick() { attach(); attached?.frame = bounds }
    }

    func makeUIView(context: Context) -> HostView {
        let v = HostView(); v.backgroundColor = .black; v.session = session; return v
    }
    func updateUIView(_ v: HostView, context: Context) { v.session = session; v.attach() }
}

/// Fullscreen capture with multi-segment recording. The user may record any
/// number of clips; they are composed into one encrypted media asset on finish.
struct CaptureView: View {
    @ObservedObject var capture: VideoCaptureSession
    let title: String
    let instruction: String
    let minSeconds: Int
    let albumID: String
    let checkItemID: String?
    let captions: [String]
    let onComplete: (MediaAsset) -> Void
    let onCancel: () -> Void

    @StateObject private var guidance = GuidanceManager.shared
    @State private var segments: [URL] = []
    @State private var showCancel = false
    @State private var showFinish = false
    @State private var status = ""
    @State private var timers: [Timer] = []
    @State private var errorMessage = ""

    private var recordedSeconds: Int { Int(capture.recordedDuration) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraLayer(session: capture).ignoresSafeArea()

            VStack {
                HStack {
                    Button { showCancel = true } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title).foregroundColor(.white).shadow(radius: 3)
                    }
                    Spacer()
                    Text(title).font(.subheadline.bold()).foregroundColor(.white)
                        .shadow(radius: 3).lineLimit(1)
                    Spacer()
                    Button { capture.switchCamera() } label: {
                        Image(systemName: "camera.rotate.fill")
                            .font(.title2).foregroundColor(.white).shadow(radius: 3)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 12)

                Spacer()

                VStack(spacing: 10) {
                    if !errorMessage.isEmpty {
                        Text(errorMessage).font(.caption).foregroundColor(.red)
                            .padding(8).background(.black.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    Text(instruction)
                        .font(.system(size: 14)).foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .background(.black.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    if capture.isRecording {
                        HStack(spacing: 8) {
                            Circle().fill(Color.red).frame(width: 10, height: 10)
                            Text("本段 \(recordedSeconds)s · 已存 \(segments.count) 段")
                                .font(.caption).foregroundColor(.white)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.black.opacity(0.55)).clipShape(Capsule())
                    } else if !segments.isEmpty {
                        Text("已录制 \(segments.count) 段 · 可继续补拍或完成")
                            .font(.caption).foregroundColor(.white)
                            .padding(8).background(.black.opacity(0.55)).clipShape(Capsule())
                    }

                    HStack(spacing: 16) {
                        if capture.isRecording {
                            Button { stopSegment() } label: {
                                Label("结束本段", systemImage: "stop.circle.fill")
                                    .font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                                    .padding(.horizontal, 24).padding(.vertical, 12)
                                    .background(Color.red.opacity(0.85)).clipShape(Capsule())
                            }
                        } else {
                            Button { startSegment() } label: {
                                Label("开始拍摄", systemImage: "record.circle")
                                    .font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                                    .padding(.horizontal, 24).padding(.vertical, 12)
                                    .background(Theme.accent).clipShape(Capsule())
                            }
                            if !segments.isEmpty {
                                Button { showFinish = true } label: {
                                    Label("完成", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                                        .padding(.horizontal, 20).padding(.vertical, 12)
                                        .background(Theme.success).clipShape(Capsule())
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .alert("放弃本次拍摄？", isPresented: $showCancel) {
            Button("继续拍摄", role: .cancel) {}
            Button("放弃", role: .destructive) { cancelAll() }
        }
        .alert("结束并生成加密视频？", isPresented: $showFinish) {
            Button("继续补拍", role: .cancel) {}
            Button("完成并保存") { finish() }
        } message: {
            Text("将把已录制的 \(segments.count) 段合并为一段，烧录引导字幕、混入语音，加密存入本机。")
        }
        .alert("处理状态", isPresented: Binding(get: { !status.isEmpty }, set: { if !$0 { status = "" } })) {
            Button("知道了") {}
        } message: { Text(status) }
        .onAppear {
            capture.configure()
            capture.startPreview()
            guidance.speak(instruction)
        }
        .onDisappear {
            timers.forEach { $0.invalidate() }
            capture.stopPreview()
            guidance.stop()
        }
    }

    private func startSegment() {
        errorMessage = ""
        guidance.speak(captions.first ?? instruction)
        let url = StorageManager.shared.tempURL(for: "seg-\(UUID().uuidString).mov")
        capture.startRecording(to: url) { [weak self] result in
            guard let self else { return }
            if let u = result {
                self.segments.append(u)
                self.guidance.speak("本段拍摄完成，可继续补拍或点击完成")
            } else {
                self.errorMessage = "本段录制失败，请重试"
            }
        }
        for (i, line) in captions.dropFirst().enumerated() {
            let t = Timer.scheduledTimer(withTimeInterval: Double((i + 1) * 12), repeats: false) { [weak self] _ in
                guard let self, self.capture.isRecording else { return }
                self.guidance.speak(line)
            }
            timers.append(t)
        }
    }

    private func stopSegment() {
        timers.forEach { $0.invalidate() }; timers.removeAll()
        capture.stopRecording()
    }

    private func cancelAll() {
        if capture.isRecording { capture.stopRecording() }
        for u in segments { CryptoManager.shared.secureWipe(u) }
        onCancel()
    }

    private func finish() {
        guard !segments.isEmpty else { return }
        let clips = segments
        Task {
            let tts = await GuidanceManager.shared.synthesizeToFile(lines: captions, name: "cap")
            do {
                let asset = try await VideoPipeline.shared.finalize(
                    rawURLs: clips, albumID: albumID, checkItemID: checkItemID,
                    captions: captions, audioURL: tts,
                    duration: Double(minSeconds)
                )
                await MainActor.run { onComplete(asset) }
            } catch {
                await MainActor.run { status = "视频处理失败：\(error.localizedDescription)" }
            }
        }
    }
}
