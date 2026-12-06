import SwiftUI

@main
struct TijianApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var auth = AuthManager.shared
    @StateObject private var albums = AlbumManager.shared
    @StateObject private var sync = NetworkSync.shared
    @StateObject private var engine = GameEngine.shared

    var body: some Scene {
        WindowGroup {
            GameRootView()
                .environmentObject(auth)
                .environmentObject(albums)
                .environmentObject(sync)
                .environmentObject(engine)
                .preferredColorScheme(.dark)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        StorageManager.shared.purgeTempDirectory()
        UIVisualEffectView.appearance().effect = nil
        return true
    }
}
