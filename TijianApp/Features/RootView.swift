import SwiftUI
import UIKit

enum Tab: Int, CaseIterable {
    case exam = 0, doctor = 1, report = 2, library = 3

    var title: String {
        switch self {
        case .exam: return "体检端"
        case .doctor: return "医生端"
        case .report: return "报告端"
        case .library: return "影像库"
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
    var needsAuth: Bool { self == .exam || self == .report }
}

struct RootView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var albums: AlbumManager
    @State private var tab: Tab = .library
    @State private var pendingTab: Tab?
    @State private var showGate = false
    @State private var gateReason = ""
    @State private var guidedAccess = UIAccessibility.isGuidedAccessEnabled

    var body: some View {
        ZStack {
            if !auth.isUnlocked {
                AuthGateView()
            } else {
                Group {
                    switch tab {
                    case .exam: ExamCoordinatorView()
                    case .doctor: DoctorHomeView()
                    case .report: ReportBrowserView()
                    case .library: LibraryView()
                    }
                }
                .overlay(alignment: .bottom) { tabBar }
                .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.guidedAccessStatusDidChangeNotification)) { _ in
                    guidedAccess = UIAccessibility.isGuidedAccessEnabled
                }
            }
        }
        .fullScreenCover(isPresented: $showGate) {
            AuthGateView()
                .onDisappear {
                    if let p = pendingTab { tab = p }
                    pendingTab = nil
                }
        }
        .onChange(of: auth.isUnlocked) { _, newValue in
            if !newValue {
                showGate = true
            } else if showGate {
                showGate = false
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button { select(t) } label: {
                    VStack(spacing: 4) {
                        Image(systemName: t.icon)
                            .font(.system(size: 22))
                        Text(t.title).font(.system(size: 11))
                    }
                    .foregroundColor(tab == t ? Theme.accent : Theme.text2)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                    .accessibilityLabel(t.title)
                }
            }
        }
        .background(.ultraThinMaterial)
        .overlay(Divider().background(Theme.surface2), alignment: .top)
    }

    private func select(_ target: Tab) {
        if target == tab { return }
        // Leaving a secure tab requires re-auth.
        if tab.needsAuth || target.needsAuth {
            pendingTab = target
            gateReason = "切换到\(target.title)需要验证"
            auth.lock()
            showGate = true
        } else {
            tab = target
        }
    }
}
