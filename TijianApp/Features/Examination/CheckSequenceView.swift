import SwiftUI

struct CheckSequenceView: View {
    @EnvironmentObject var albums: AlbumManager
    let session: ExamSession
    let itemIDs: [String]
    @Binding var completed: [String]
    let onFinish: () -> Void

    @State private var currentIndex = 0
    @State private var showSocksNote = false

    private var items: [CheckItem] {
        itemIDs.compactMap { id in albums.config.items.first { $0.id == id } }
    }
    private var current: CheckItem? { currentIndex < items.count ? items[currentIndex] : nil }

    var body: some View {
        VStack(spacing: 0) {
            if let item = current {
                HStack {
                    Text("第 \(currentIndex + 1) / \(items.count) 项")
                        .font(.caption).foregroundColor(Theme.text2)
                    Spacer()
                    Text(item.name).font(.headline).foregroundColor(Theme.text)
                }
                .padding(16)

                CheckItemView(
                    item: item,
                    albumID: session.albumID,
                    onDone: {
                        if !completed.contains(item.id) { completed.append(item.id) }
                        currentIndex += 1
                        if currentIndex >= items.count { onFinish() }
                    }
                )
            } else {
                AwaitingDoctorView(session: session) { onFinish() }
            }
        }
    }
}

struct CheckItemView: View {
    let item: CheckItem
    let albumID: String
    let onDone: () -> Void

    @State private var stepIndex = 0
    @State private var capturedAssets: [String] = []
    @State private var showCapture = false
    @State private var randomActions: [String] = []
    @State private var showPhoto = false

    private var step: CheckStep? { stepIndex < item.steps.count ? item.steps[stepIndex] : nil }

    var body: some View {
        VStack(spacing: 0) {
            if let step {
                ScrollView {
                    VStack(spacing: 16) {
                        HStack {
                            Label("步骤 \(stepIndex + 1)/\(item.steps.count)", systemImage: "number")
                                .font(.caption).foregroundColor(Theme.accent)
                            Spacer()
                            Label("\(step.holdSeconds) 秒", systemImage: "timer")
                                .font(.caption).foregroundColor(Theme.text2)
                        }
                        Text(step.title).font(.title3.bold()).foregroundColor(Theme.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(step.instruction).font(.system(size: 15)).foregroundColor(Theme.text2)
                            .lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading)

                        if item.id == "surgery" && !randomActions.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("系统随机动作序列").font(.caption.bold()).foregroundColor(Theme.accent2)
                                ForEach(randomActions, id: \.self) { a in
                                    HStack {
                                        Image(systemName: "bolt.fill").font(.caption2).foregroundColor(Theme.accent2)
                                        Text(a).font(.footnote).foregroundColor(Theme.text2)
                                    }
                                }
                            }
                            .padding(14).frame(maxWidth: .infinity, alignment: .leading).cardBackground()
                        }

                        if step.requiresPhoto {
                            PhotoStrip(count: capturedAssets.filter { $0.hasPrefix("photo") }.count, total: step.photoCount)
                        }
                    }
                    .padding(20)
                }

                VStack(spacing: 10) {
                    Button {
                        if item.id == "surgery" && step.title.contains("缓冲") { /* no capture */ }
                        showCapture = true
                    } label: {
                        Label("拍摄本步骤视频", systemImage: "video.circle.fill").primaryButton()
                    }.padding(.horizontal, 20)

                    if step.requiresPhoto {
                        Button { showPhoto = true } label: {
                            Label("补充照片（\(step.photoCount) 张）", systemImage: "camera")
                                .font(.subheadline).foregroundColor(Theme.accent)
                        }
                    }

                    Button("跳过本步骤（不推荐）") { nextStep() }
                        .font(.caption).foregroundColor(Theme.text2.opacity(0.7))
                }
                .padding(.vertical, 14)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundColor(Theme.success)
                    Text("\(item.name) 检查完成").font(.title2.bold()).foregroundColor(Theme.text)
                    Button(action: onDone) { Text("继续下一项").primaryButton() }.padding(.horizontal, 20)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            GuidanceManager.shared.speak("\(item.name)检查开始。\(step?.instruction ?? "")")
            if item.id == "surgery" { randomActions = randomSurgeryActions() }
        }
        .sheet(isPresented: $showCapture) {
            if let step {
                CaptureView(
                    capture: VideoCaptureSession(), title: "\(item.name) · \(step.title)",
                    instruction: step.instruction,
                    minSeconds: step.holdSeconds, albumID: albumID, checkItemID: item.id,
                    captions: [step.instruction] + (item.id == "surgery" ? randomActions : []),
                    onComplete: { asset in capturedAssets.append(asset.id); dismissAndAdvance() },
                    onCancel: {}
                )
            }
        }
        .sheet(isPresented: $showPhoto) {
            if let step {
                PhotoCaptureView(albumID: albumID) { asset in
                    var a = asset; a.checkItemID = item.id; a.stepIndex = stepIndex
                    a.caption = step.title
                    capturedAssets.append(a.id)
                }
            }
        }
    }

    private func dismissAndAdvance() { showCapture = false; nextStep() }
    private func nextStep() { stepIndex += 1; if stepIndex < item.steps.count { GuidanceManager.shared.speak(item.steps[stepIndex].instruction) } }

    private func randomSurgeryActions() -> [String] {
        let pool = [
            "向左转体，展示躯干旋转", "双臂前平举保持五秒", "高抬腿十次",
            "单脚站立十秒", "缓慢深蹲五次", "闭眼原地踏步",
            "俯卧小燕飞三次", "仰卧起坐三次", "右腿后踢腿", "双手背后交叉"
        ]
        return Array(pool.shuffled().prefix(6))
    }
}

struct PhotoStrip: View {
    let count: Int
    let total: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Image(systemName: i < count ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(i < count ? Theme.success : Theme.text2)
            }
            Text("照片 \(count)/\(total)").font(.caption).foregroundColor(Theme.text2)
        }
    }
}
