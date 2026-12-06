import SwiftUI
import UIKit

enum AppModule: String, CaseIterable, Identifiable {
    case exam, doctor, report, library
    var id: String { rawValue }

    var title: String {
        switch self {
        case .exam: return "体检中心"
        case .doctor: return "医生工作站"
        case .report: return "报告中心"
        case .library: return "影像资料库"
        }
    }
    var subtitle: String {
        switch self {
        case .exam: return "独立引导式体检流程"
        case .doctor: return "检查相册与报告撰写"
        case .report: return "查看与导出体检报告"
        case .library: return "按时间戳归档的全部影像"
        }
    }
    var icon: String {
        switch self {
        case .exam: return "stethoscope"
        case .doctor: return "cross.case.fill"
        case .report: return "doc.text.magnifyingglass"
        case .library: return "photo.stack"
        }
    }
    var gradient: [Color] {
        switch self {
        case .exam: return [Theme.accent, Theme.accent2]
        case .doctor: return [Theme.success, Theme.accent]
        case .report: return [Theme.accent2, Theme.danger]
        case .library: return [Color(UIColor(red: 0.17, green: 0.48, blue: 0.48, alpha: 1)), Theme.accent]
        }
    }
    var needsExitAuth: Bool { self == .exam || self == .report }
}

struct RootView: View {
    @EnvironmentObject var auth: AuthManager
    @State private var active: AppModule?
    @State private var pendingExit: AppModule?
    @State private var showExitGate = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if let module = active {
                ModuleContainer(module: module, onExit: { requestExit(module) })
                    .environment(\.moduleExit) { requestExit(module) }
            } else {
                LauncherView { module in
                    // Entering any module is frictionless.
                    active = module
                }
            }
        }
        .fullScreenCover(isPresented: $showExitGate) {
            ExitGateView(
                onVerified: {
                    showExitGate = false
                    active = nil
                    pendingExit = nil
                },
                onCancel: {
                    showExitGate = false   // stay inside the module
                    pendingExit = nil
                }
            )
        }
    }

    private func requestExit(_ module: AppModule) {
        if module.needsExitAuth {
            pendingExit = module
            showExitGate = true
        } else {
            active = nil
        }
    }
}

// MARK: - Launcher (four independent entries)

struct LauncherView: View {
    let open: (AppModule) -> Void
    @State private var guided = UIAccessibility.isGuidedAccessEnabled

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("健康体检中心").font(.largeTitle.bold()).foregroundColor(Theme.text)
                        Text("请选择要进入的模块").font(.subheadline).foregroundColor(Theme.text2)
                    }
                    .padding(.top, 24)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                        ForEach(AppModule.allCases) { m in
                            Button { open(m) } label: { ModuleCard(module: m) }
                                .accessibilityLabel("进入\(m.title)")
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("全部影像 AES-256-GCM 加密，仅存本机", systemImage: "lock.shield.fill")
                        Label("体检与报告模块退出需验证密钥或生物识别", systemImage: "hand.raised.fill")
                        if guided {
                            Label("引导式访问已开启", systemImage: "hand.tap.fill")
                        }
                    }
                    .font(.caption).foregroundColor(Theme.text2)
                    .padding(14).cardBackground()

                    Spacer(minLength: 20)
                }
                .padding(20)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.guidedAccessStatusDidChangeNotification)) { _ in
            guided = UIAccessibility.isGuidedAccessEnabled
        }
    }
}

struct ModuleCard: View {
    let module: AppModule
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(colors: module.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                Image(systemName: module.icon).font(.title2).foregroundColor(.white)
            }
            Text(module.title).font(.headline).foregroundColor(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(module.subtitle).font(.caption).foregroundColor(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                Image(systemName: module.needsExitAuth ? "lock.fill" : "lock.open.fill")
                Text(module.needsExitAuth ? "退出需验证" : "自由进出")
            }
            .font(.caption2).foregroundColor(module.needsExitAuth ? Theme.accent2 : Theme.text2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.surface2, lineWidth: 1))
    }
}

// MARK: - Module host

struct ModuleContainer: View {
    let module: AppModule
    let onExit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ModuleExitButton()
                Spacer()
                if module.needsExitAuth {
                    Label("退出需验证", systemImage: "lock.fill")
                        .font(.caption2).foregroundColor(Theme.text2)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Theme.surface.opacity(0.6))

            switch module {
            case .exam: ExamCoordinatorView()
            case .doctor: DoctorHomeView()
            case .report: ReportBrowserView()
            case .library: LibraryView()
            }
        }
    }
}
