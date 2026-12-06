import Foundation
import AVFoundation
import UIKit
import CryptoKit

// MARK: - Capture session

/// AVFoundation capture + recording. State is mutated only on `sessionQueue`;
/// @Published UI state is explicitly hopped to the main queue.
final class VideoCaptureSession: NSObject, ObservableObject {

    @Published var isRecording = false
    @Published var recordedDuration: TimeInterval = 0
    @Published var errorMessage: String?

    let session = AVCaptureSession()
    private var videoInput: AVCaptureDeviceInput?
    private var photoOutput = AVCapturePhotoOutput()
    private var assetWriter: AVAssetWriter?
    private var videoWriterInput: AVAssetWriterInput?
    private var audioWriterInput: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var timer: Timer?
    private var stillCompletion: ((Data?) -> Void)?
    private let sessionQueue = DispatchQueue(label: "com.local.tijian.capture")

    // Guarded by sessionQueue
    private var recording = false
    private var startMediaTime: CMTime = .zero
    private var sessionStart = Date()
    private var outputURL: URL?

    private let stateLock = NSLock()
    private var _recordingFlag = false
    private var recordingFlag: Bool {
        get { stateLock.lock(); defer { stateLock.unlock() }; return _recordingFlag }
        set { stateLock.lock(); _recordingFlag = newValue; stateLock.unlock() }
    }

    var previewLayer: AVCaptureVideoPreviewLayer?

    override init() { super.init() }

    func configure(position: AVCaptureDevice.Position = .front) {
        sessionQueue.async {
            self.session.beginConfiguration()
            self.session.sessionPreset = .hd1280x720

            if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
               let input = try? AVCaptureDeviceInput(device: device), self.session.canAddInput(input) {
                if let old = self.videoInput { self.session.removeInput(old) }
                self.session.addInput(input)
                self.videoInput = input
            }
            if !self.session.outputs.contains(where: { $0 === self.photoOutput }),
               self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }
            let hasData = self.session.outputs.contains { $0 is AVCaptureVideoDataOutput }
            if !hasData {
                let out = AVCaptureVideoDataOutput()
                out.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                out.alwaysDiscardsLateVideoFrames = true
                out.setSampleBufferDelegate(self, queue: self.sessionQueue)
                if self.session.canAddOutput(out) { self.session.addOutput(out) }
            }
            self.session.commitConfiguration()
            DispatchQueue.main.async {
                if self.previewLayer == nil {
                    let layer = AVCaptureVideoPreviewLayer(session: self.session)
                    layer.videoGravity = .resizeAspectFill
                    self.previewLayer = layer
                }
            }
        }
    }

    func startPreview() {
        sessionQueue.async { if !self.session.isRunning { self.session.startRunning() } }
    }

    func stopPreview() {
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    func switchCamera() {
        let current = videoInput?.device.position ?? .front
        configure(position: current == .front ? .back : .front)
        startPreview()
    }

    func startRecording(to url: URL) {
        sessionQueue.async {
            guard !self.recordingFlag else { return }
            self.outputURL = url
            do {
                let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: 1280, AVVideoHeightKey: 720,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 4_000_000,
                        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                    ],
                ]
                let vi = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                vi.expectsMediaDataInRealTime = true
                let ai = AVAssetWriterInput(
                    mediaType: .audio,
                    outputSettings: [
                        AVFormatIDKey: kAudioFormatMPEG4AAC,
                        AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2,
                        AVEncoderBitRateKey: 128_000,
                    ]
                )
                ai.expectsMediaDataInRealTime = true
                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: vi,
                    sourcePixelBufferAttributes: [
                        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    ]
                )
                if writer.canAdd(vi) { writer.add(vi) }
                if writer.canAdd(ai) { writer.add(ai) }
                writer.startWriting()
                self.assetWriter = writer
                self.videoWriterInput = vi
                self.audioWriterInput = ai
                self.adaptor = adaptor
                self.startMediaTime = .zero
                self.sessionStart = Date()
                self.recordingFlag = true
                self.recording = true
                let start = self.sessionStart
                DispatchQueue.main.async {
                    self.recordedDuration = 0
                    self.isRecording = true
                    self.timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                        DispatchQueue.main.async { self.recordedDuration = Date().timeIntervalSince(start) }
                    }
                }
            } catch {
                DispatchQueue.main.async { self.errorMessage = error.localizedDescription }
            }
        }
    }

    func stopRecording(completion: @escaping (URL?) -> Void) {
        sessionQueue.async {
            guard self.recordingFlag else { DispatchQueue.main.async { completion(nil) }; return }
            self.recordingFlag = false
            self.recording = false
            let writer = self.assetWriter
            let vi = self.videoWriterInput
            let ai = self.audioWriterInput
            let out = self.outputURL
            DispatchQueue.main.async {
                self.timer?.invalidate(); self.timer = nil
                self.isRecording = false
            }
            vi?.markAsFinished()
            ai?.markAsFinished()
            writer?.finishWriting {
                DispatchQueue.main.async { completion(out) }
            }
        }
    }

    func captureStill(completion: @escaping (Data?) -> Void) {
        stillCompletion = completion
        let settings = AVCapturePhotoSettings()
        sessionQueue.async { self.photoOutput.capturePhoto(with: settings, delegate: self) }
    }

}

extension VideoCaptureSession: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = photo.fileDataRepresentation()
        DispatchQueue.main.async {
            self.stillCompletion?(data)
            self.stillCompletion = nil
        }
    }
}

extension VideoCaptureSession: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard recordingFlag, let writer = assetWriter, writer.status == .writing else { return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        if startMediaTime == .zero { startMediaTime = pts }
        let relative = CMTimeSubtract(pts, startMediaTime)

        if let desc = sampleBuffer.formatDescription {
            let mt = desc.mediaType
            if mt == .video {
                guard let pixel = CMSampleBufferGetImageBuffer(sampleBuffer),
                      let input = videoWriterInput, input.isReadyForMoreMediaData else { return }
                adaptor?.append(pixel, withPresentationTime: relative)
            } else if mt == .audio {
                guard let input = audioWriterInput, input.isReadyForMoreMediaData else { return }
                var buffer = sampleBuffer
                _ = input.append(&buffer)
            }
        }
    }
}

// MARK: - Finalization (overlay + audio mix + encryption)

enum PipelineError: Error {
    case noVideoTrack
    case compositionFailed
    case exportFailed(String)
}

final class VideoPipeline {

    static let shared = VideoPipeline()
    private let crypto = CryptoManager.shared
    private let storage = StorageManager.shared

    /// Burns guidance captions into the video frames and mixes the offline
    /// TTS track, then encrypts the result into the album and produces an
    /// encrypted thumbnail. Returns the created MediaAsset.
    func finalize(
        rawURL: URL,
        albumID: String,
        checkItemID: String?,
        captions: [String],
        audioURL: URL?,
        duration: TimeInterval
    ) async throws -> MediaAsset {
        let assetID = UUID().uuidString
        let plainName = "final-\(assetID).mp4"
        let plainURL = storage.tempURL(for: plainName)
        try await compose(rawURL: rawURL, captions: captions, audioURL: audioURL, to: plainURL)

        guard let key = try crypto.albumKey(for: albumID) else { throw PipelineError.compositionFailed }

        let encName = "media-\(assetID).enc"
        let encURL = storage.mediaURL(for: encName)
        try crypto.encryptFile(at: plainURL, to: encURL, key: key)
        crypto.secureWipe(plainURL)

        var thumbName: String?
        if let thumbData = try await thumbnail(from: encURL, key: key, albumID: albumID) {
            let name = "thumb-\(assetID).enc"
            try crypto.seal(thumbData, using: key).write(to: storage.mediaURL(for: name), options: .atomic)
            thumbName = name
        }
        if let a = audioURL { try? FileManager.default.removeItem(at: a) }
        try? FileManager.default.removeItem(at: rawURL)

        return MediaAsset(
            id: assetID, albumID: albumID, kind: .video,
            encryptedFileName: encName, thumbFileName: thumbName,
            duration: duration, createdAt: Date(), checkItemID: checkItemID,
            stepIndex: 0, segmentIndex: 0, caption: captions.first
        )
    }

    private func compose(
        rawURL: URL, captions: [String], audioURL: URL?, to output: URL
    ) async throws {
        let source = AVAsset(url: rawURL)
        guard let videoTrack = source.tracks(withMediaType: .video).first else { throw PipelineError.noVideoTrack }

        let composition = AVMutableComposition()
        guard let compVideo = composition.addMutableTrack(
            withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
        ) else { throw PipelineError.compositionFailed }
        try compVideo.insertTimeRange(
            CMTimeRange(start: .zero, duration: videoTrack.timeRange.duration),
            of: videoTrack, at: .zero
        )

        if let audioURL, let ttsAsset = try? AVAsset(url: audioURL),
           let ttsTrack = ttsAsset.tracks(withMediaType: .audio).first,
           let compAudio = composition.addMutableTrack(
            withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            let ttsRange = CMTimeRange(
                start: .zero,
                duration: CMTimeMinimum(ttsTrack.timeRange.duration, videoTrack.timeRange.duration)
            )
            try? compAudio.insertTimeRange(ttsRange, of: ttsTrack, at: .zero)
        }

        let videoComposition = AVMutableVideoComposition()
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.renderSize = CGSize(width: 720, height: 1280)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: compVideo.timeRange.duration)
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compVideo)
        let natural = videoTrack.naturalSize
        let scale = max(720 / natural.width, 1280 / natural.height)
        let tx = (720 - natural.width * scale) / 2
        let ty = (1280 - natural.height * scale) / 2
        var transform = CGAffineTransform(scaleX: scale, y: scale)
        transform = transform.translatedBy(x: tx / scale, y: ty / scale)
        layerInstruction.setTransform(transform, at: .zero)
        instruction.layerInstructions = [layerInstruction]
        videoComposition.instructions = [instruction]

        // Burned-in subtitle layer
        let overlay = CALayer()
        overlay.frame = CGRect(x: 0, y: 0, width: 720, height: 1280)

        let backdrop = CALayer()
        backdrop.frame = CGRect(x: 16, y: 1120, width: 688, height: 116)
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.62).cgColor
        backdrop.cornerRadius = 12
        overlay.addSublayer(backdrop)

        let textLayer = CATextLayer()
        textLayer.frame = CGRect(x: 30, y: 1132, width: 660, height: 92)
        textLayer.font = UIFont.systemFont(ofSize: 30, weight: .semibold)
        textLayer.fontSize = 30
        textLayer.foregroundColor = UIColor.white.cgColor
        textLayer.alignmentMode = .center
        textLayer.wrapped = true
        textLayer.contentsScale = 2
        textLayer.string = captions.joined(separator: "  ")
        overlay.addSublayer(textLayer)

        let badge = CATextLayer()
        badge.frame = CGRect(x: 30, y: 40, width: 660, height: 40)
        badge.font = UIFont.systemFont(ofSize: 22, weight: .medium)
        badge.fontSize = 22
        badge.foregroundColor = UIColor.white.withAlphaComponent(0.85).cgColor
        badge.string = "体检记录 · 本机加密存储"
        badge.contentsScale = 2
        overlay.addSublayer(badge)

        let parent = CALayer()
        parent.frame = CGRect(x: 0, y: 0, width: 720, height: 1280)
        parent.addSublayer(overlay)

        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: overlay, in: parent
        )

        guard let exporter = AVAssetExportSession(
            asset: composition, presetName: AVAssetExportPresetHighestQuality
        ) else { throw PipelineError.compositionFailed }
        exporter.videoComposition = videoComposition
        exporter.outputURL = output
        exporter.outputFileType = .mp4
        exporter.shouldOptimizeForNetworkUse = false

        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            exporter.exportAsynchronously { c.resume() }
        }
        if exporter.status != .completed {
            throw PipelineError.exportFailed(exporter.error?.localizedDescription ?? "unknown")
        }
    }

    private func thumbnail(from encURL: URL, key: SymmetricKey, albumID: String) async throws -> Data? {
        let plain = storage.tempURL(for: "thumb-src-\(UUID().uuidString).mp4")
        try crypto.decryptFile(at: encURL, to: plain, key: key)
        defer { crypto.secureWipe(plain) }

        let asset = AVAsset(url: plain)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 400, height: 400)
        let time = CMTime(seconds: min(1.0, asset.duration.seconds), preferredTimescale: 600)
        let cg = try generator.copyCGImage(at: time, actualTime: nil)
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.7)
    }

    // MARK: - Photos

    func savePhoto(data: Data, albumID: String, checkItemID: String?) throws -> MediaAsset {
        guard let key = try crypto.albumKey(for: albumID) else { throw PipelineError.compositionFailed }
        let id = UUID().uuidString
        let encName = "photo-\(id).enc"
        try crypto.seal(data, using: key).write(to: storage.mediaURL(for: encName), options: .atomic)
        let thumbName = "thumb-\(id).enc"
        if let img = UIImage(data: data), let jpg = img.jpegData(compressionQuality: 0.35) {
            try crypto.seal(jpg, using: key).write(to: storage.mediaURL(for: thumbName), options: .atomic)
        }
        return MediaAsset(
            id: id, albumID: albumID, kind: .photo,
            encryptedFileName: encName, thumbFileName: thumbName,
            duration: nil, createdAt: Date(), checkItemID: checkItemID,
            stepIndex: 0, segmentIndex: 0, caption: nil
        )
    }
}
