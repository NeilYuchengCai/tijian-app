import SwiftUI
import AVFoundation
import UIKit

struct CameraLayer: UIViewRepresentable {
    let session: VideoCaptureSession

    final class HostView: UIView {
        weak var session: VideoCaptureSession?
        private var attachedLayer: AVCaptureVideoPreviewLayer?
        private var displayLink: CADisplayLink?

        override func layoutSubviews() {
            super.layoutSubviews()
            attachIfNeeded()
            attachedLayer?.frame = bounds
        }

        func attachIfNeeded() {
            guard attachedLayer == nil, let layer = session?.previewLayer else { return }
            layer.frame = bounds
            layer.videoGravity = .resizeAspectFill
            self.layer.insertSublayer(layer, at: 0)
            attachedLayer = layer
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil {
                attachIfNeeded()
                displayLink = CADisplayLink(target: self, selector: #selector(tick))
                displayLink?.add(to: .main, forMode: .common)
            } else {
                displayLink?.invalidate(); displayLink = nil
            }
        }

        @objc private func tick() { attachIfNeeded(); attachedLayer?.frame = bounds }
    }

    func makeUIView(context: Context) -> HostView {
        let v = HostView()
        v.backgroundColor = .black
        v.session = session
        return v
    }

    func updateUIView(_ uiView: HostView, context: Context) {
        uiView.session = session
        uiView.attachIfNeeded()
    }
}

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
    @State private var phase: Phase = .ready
    @State private var recordedURL: URL?
    @State private var segment = 1
    @State private var accumulated: TimeInterval = 0
    @State private var showCancelConfirm = false
    @State private var guidanceTimers: [Timer] = []

    enum Phase { case ready, recording, reviewing }

    private var progress: Double {
        min(1, (accumulated + capture.recordedDuration) / Double(max(1, minSeconds)))
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                CameraLayer(session: capture)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, 16)

                VStack(spacing: 12) {
                    Text(instruction)
                        .font(.system(size: 15)).foregroundColor(Theme.text2)
                        .multilineTextAlignment(.center).padding(.horizontal)

                    if phase == .recording {
                        ProgressView(value: progress).tint(Theme.accent)
                        Text("已录制 \(Int(accumulated + capture.recordedDuration))s / 至少 \(minSeconds)s")
                            .font(.caption).foregroundColor(Theme.text2)
                    }
                    controls
                }
                .padding(.vertical, 18)
            }
        }
        .onAppear {
            capture.configure()
            capture.startPreview()
            guidance.speak(instruction)
        }
        .onDisappear {
            guidanceTimers.forEach { $0.invalidate() }
            capture.stopPreview()
            guidance.stop()
        }
        .alert("放弃本次拍摄？", isPresented: $showCancelConfirm) {
            Button("继续拍摄", role: .cancel) {}
            Button("放弃", role: .destructive) { cancel() }
        }
    }

    private var header: some View {
        HStack {
            Button { showCancelConfirm = true } label: {
                Image(systemName: "xmark").font(.title3).foregroundColor(Theme.text)
            }
            Spacer()
            Text(title).font(.headline).foregroundColor(Theme.text)
            Spacer()
            Button { capture.switchCamera() } label: {
                Image(systemName: "camera.rotate").font(.title3).foregroundColor(Theme.text)
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private var controls: some View {
        switch phase {
        case .ready:
            Button { startSegment() } label: {
                Label("开始拍摄", systemImage: "record.circle").primaryButton()
            }.padding(.horizontal, 24)
        case .recording:
            Button {
                guidance.speak("本段拍摄完成，请按提示继续")
                guidanceTimers.forEach { $0.invalidate() }
                guidanceTimers.removeAll()
                capture.stopRecording { url in
                    guard let url else { return }
                    accumulated += capture.recordedDuration
                    recordedURL = url
                    if accumulated >= Double(minSeconds) { finish() } else { phase = .reviewing }
                }
            } label: {
                Label("结束本段", systemImage: "stop.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.danger)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }.padding(.horizontal, 24)
        case .reviewing:
            VStack(spacing: 12) {
                Text("本段不足 \(minSeconds) 秒，将进入补拍")
                    .font(.subheadline).foregroundColor(Theme.text2)
                Button {
                    segment += 1
                    guidance.speak("请补拍第 \(segment) 段，从当前动作继续")
                    phase = .ready
                } label: {
                    Label("补拍第 \(segment) 段", systemImage: "arrow.clockwise.circle").primaryButton()
                }.padding(.horizontal, 24)
                Button("使用已拍部分完成") { finish() }
                    .font(.footnote).foregroundColor(Theme.text2)
            }
        }
    }

    private func startSegment() {
        guidance.speak(captions.first ?? instruction)
        let temp = StorageManager.shared.tempURL(for: "raw-\(UUID().uuidString).mp4")
        capture.startRecording(to: temp)
        phase = .recording

        for (i, line) in captions.dropFirst().enumerated() {
            let t = Timer.scheduledTimer(withTimeInterval: Double((i + 1) * 12), repeats: false) { _ in
                if phase == .recording { guidance.speak(line) }
            }
            guidanceTimers.append(t)
        }
    }

    private func finish() {
        guard let url = recordedURL else { return }
        Task {
            let tts = await GuidanceManager.shared.synthesizeToFile(lines: captions, name: "cap")
            do {
                let asset = try await VideoPipeline.shared.finalize(
                    rawURL: url, albumID: albumID, checkItemID: checkItemID,
                    captions: captions, audioURL: tts, duration: accumulated
                )
                await MainActor.run { onComplete(asset) }
            } catch {
                await MainActor.run { guidance.speak("视频处理失败，请重试") }
            }
        }
    }

    private func cancel() {
        if recordedURL != nil { CryptoManager.shared.secureWipe(recordedURL!) }
        onCancel()
    }
}
