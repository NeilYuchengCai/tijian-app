import SwiftUI

enum ExamStep: Int, CaseIterable {
    case selection = 0, consent, signature, personalInfo, verification, dressing, undressing, checks, awaiting

    var title: String {
        switch self {
        case .selection: return "选择体检项目"
        case .consent: return "知情同意"
        case .signature: return "签名确认"
        case .personalInfo: return "个人信息"
        case .verification: return "真人验证"
        case .dressing: return "准备"
        case .undressing: return "脱衣记录"
        case .checks: return "项目检查"
        case .awaiting: return "等待确认"
        }
    }
}

struct ExamCoordinatorView: View {
    @EnvironmentObject var albums: AlbumManager
    @State private var session: ExamSession?
    @State private var step: ExamStep = .selection
    @State private var selected: Set<String> = []
    @State private var checkedItems: [String] = []
    @State private var capturedAssets: [String] = []
    @State private var showResume = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if let s = session {
                content(s)
            } else {
                ExamLandingView(startNew: startNew, showResume: $showResume)
                    .onAppear { showResume = albums.sessions.values.contains { $0.status != .cancelled && !$0.doctorConfirmed } }
            }
        }
    }

    @ViewBuilder
    private func content(_ s: ExamSession) -> some View {
        VStack(spacing: 0) {
            progressBar
            switch step {
            case .selection:
                ItemSelectionView(selected: $selected) { startChecks() }
            case .consent:
                ConsentView { advance(to: .signature) }
            case .signature:
                SignatureView(albumID: s.albumID) { asset in
                    var u = s; u.signatureAssetID = asset.id; u.consentSignedAt = Date(); u.status = .signature
                    albums.updateSession(u); session = u
                    albums.addAsset(asset, to: u.albumID)
                    advance(to: .personalInfo)
                }
            case .personalInfo:
                PersonalInfoView(session: s) { info in
                    var u = s; u.personalInfo = info; u.status = .verification
                    albums.updateSession(u); session = u
                    advance(to: .verification)
                }
            case .verification:
                VerificationView(albumID: s.albumID, session: s) { id in
                    var info = s.personalInfo ?? PersonalInfo(
                        fullName: "", gender: "", birthDate: Date(), idNumber: "", phone: "",
                        height: "", weight: "", allergies: "", notes: ""
                    )
                    info.verificationVideoID = id
                    var u = s; u.personalInfo = info; u.status = .dressing
                    albums.updateSession(u); session = u
                    advance(to: .dressing)
                }
            case .dressing:
                DressingWaitView { advance(to: .undressing) }
            case .undressing:
                UndressView(albumID: s.albumID) {
                    advance(to: .checks)
                }
            case .checks:
                CheckSequenceView(
                    session: s,
                    itemIDs: s.selectedItemIDs,
                    completed: $checkedItems
                ) {
                    var u = s; u.status = .awaitingDoctor; albums.updateSession(u); session = u
                    advance(to: .awaiting)
                }
            case .awaiting:
                AwaitingDoctorView(session: s) { session = nil; step = .selection; selected = [] }
            }
        }
    }

    private var progressBar: some View {
        HStack(spacing: 6) {
            ForEach(ExamStep.allCases, id: \.self) { st in
                RoundedRectangle(cornerRadius: 3)
                    .fill(st.rawValue <= step.rawValue ? Theme.accent : Theme.surface2)
                    .frame(height: 4)
            }
        }
        .padding(.horizontal, 20).padding(.top, 12)
    }

    private func startNew() {
        do {
            let s = try albums.createSession(selectedItemIDs: [])
            session = s; step = .selection; selected = []; checkedItems = []
        } catch { /* surface error in UI */ }
    }

    private func startChecks() {
        guard let s = session, !selected.isEmpty else { return }
        var u = s; u.selectedItemIDs = selected.sorted(); u.status = .consent
        albums.updateSession(u); session = u
        advance(to: .consent)
    }

    private func advance(to next: ExamStep) {
        withAnimation { step = next }
        GuidanceManager.shared.speak(ExamStep(rawValue: next.rawValue)?.title ?? "")
    }
}

struct ExamLandingView: View {
    let startNew: () -> Void
    @Binding var showResume: Bool

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "stethoscope.circle.fill")
                .font(.system(size: 72)).foregroundColor(Theme.accent)
            Text("体检中心").font(.largeTitle.bold()).foregroundColor(Theme.text)
            Text("全程语音引导 · 单人独立完成 · 影像本机加密")
                .font(.subheadline).foregroundColor(Theme.text2)

            VStack(spacing: 12) {
                Label("勾选项目 → 知情同意 → 签名确认", systemImage: "checkmark.circle")
                Label("个人信息 → 真人验证 → 脱衣记录", systemImage: "checkmark.circle")
                Label("逐项检查（语音报动作 + 时长校验）", systemImage: "checkmark.circle")
                Label("完成后等待医生工作站确认", systemImage: "checkmark.circle")
            }
            .font(.footnote).foregroundColor(Theme.text2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding().cardBackground()

            Button(action: startNew) { Text("开始新的体检").primaryButton() }
            if showResume { Text("提示：存在未完成的体检，可在医生工作站查看").font(.caption).foregroundColor(Theme.text2) }
            Spacer()
        }
        .padding(28)
    }
}
