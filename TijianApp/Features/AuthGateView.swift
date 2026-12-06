import SwiftUI
import LocalAuthentication

struct AuthGateView: View {
    @EnvironmentObject var auth: AuthManager
    @State private var code = ""
    @State private var confirm = ""
    @State private var settingUp = false
    @State private var message = ""
    @State private var showBiometric = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(LinearGradient(colors: [Theme.accent, Theme.accent2],
                                                    startPoint: .topLeading, endPoint: .bottomTrailing))

                Text(settingUp ? "设置进入密钥" : "验证身份")
                    .font(.title.bold()).foregroundColor(Theme.text)
                Text(settingUp ? "首次进入需要设置至少 6 位密钥，请牢记" : "请输入密钥或使用生物识别")
                    .font(.subheadline).foregroundColor(Theme.text2)
                    .multilineTextAlignment(.center)

                if auth.isPasscodeSet || settingUp {
                    SecureField("密钥", text: $code)
                        .textContentType(.password)
                        .keyboardType(.numberPad)
                        .padding()
                        .background(Theme.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundColor(Theme.text)
                        .accessibilityLabel("密钥输入框")

                    if settingUp {
                        SecureField("再次确认密钥", text: $confirm)
                            .textContentType(.password)
                            .keyboardType(.numberPad)
                            .padding()
                            .background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .foregroundColor(Theme.text)
                            .accessibilityLabel("确认密钥输入框")
                    }

                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundColor(Theme.danger)
                    }

                    Button(action: submit) {
                        Text(settingUp ? "确认设置" : "进入")
                            .primaryButton()
                    }

                    if auth.biometricAvailable() && !settingUp {
                        Button {
                            Task {
                                do {
                                    try await auth.authenticateBiometric()
                                    auth.unlock()
                                } catch { message = "生物识别未通过" }
                            }
                        } label: {
                            Label(auth.biometryType() == .faceID ? "使用面容 ID" : "使用触控 ID",
                                  systemImage: auth.biometryType() == .faceID ? "faceid" : "touchid")
                            .foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }

                    if auth.isLockedOut(), let deadline = auth.lockoutDeadline() {
                        Text("尝试次数过多，请等待 \(deadline, style: .time) 后重试")
                            .font(.footnote).foregroundColor(Theme.danger)
                    }
                } else {
                    Button { settingUp = true } label: {
                        Text("设置密钥").primaryButton()
                    }
                }

                Spacer()
                Text("所有数据仅存于本机，采用 AES-256-GCM 加密")
                    .font(.caption).foregroundColor(Theme.text2.opacity(0.7))
            }
            .padding(32)
        }
        .onAppear { showBiometric = auth.biometricAvailable() }
    }

    private func submit() {
        if settingUp {
            guard code.count >= 6 else { message = "密钥至少 6 位"; return }
            guard code == confirm else { message = "两次输入不一致"; return }
            do {
                try auth.setPasscode(code)
                settingUp = false
                message = "密钥已设置，请重新输入以进入"
                code = ""; confirm = ""
            } catch { message = "设置失败" }
        } else {
            if auth.verifyPasscode(code) {
                auth.unlock()
                code = ""
            } else {
                message = "密钥错误，剩余 \(auth.remainingAttempts()) 次"
                code = ""
            }
        }
    }
}
