import SwiftUI
import UIKit

enum PasscodeFlowMode: Identifiable {
    case unlock
    case setup
    case change
    case disable

    var id: String {
        switch self {
        case .unlock: return "unlock"
        case .setup: return "setup"
        case .change: return "change"
        case .disable: return "disable"
        }
    }
}

struct LockScreenView: View {
    let mode: PasscodeFlowMode
    @ObservedObject var lockManager: AppLockManager
    let onWipeData: () -> Void
    let onDismiss: () -> Void

    @State private var enteredDigits: String = ""
    @State private var firstNewPin: String = ""
    @State private var changeVerifiedCurrent: Bool = false
    @State private var errorHint: String?
    @State private var shakeOffset: CGFloat = 0
    @State private var didTriggerAutoBiometric: Bool = false

    private let pinLength = 4

    var body: some View {
        ZStack {
            ShieldTheme.bgDark
                .ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    if mode != .unlock {
                        Button("Hủy") {
                            onDismiss()
                        }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.8))
                    }
                    Spacer()
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .frame(height: 36)

                Spacer(minLength: 4)

                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [ShieldTheme.emerald.opacity(0.24), ShieldTheme.cyan.opacity(0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 72, height: 72)

                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(ShieldTheme.emerald)
                    }

                    Text(headerTitle)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundColor(.white)

                    Text(stepSubtitle)
                        .font(.system(size: 14))
                        .foregroundColor(errorHint == nil ? Color.white.opacity(0.68) : ShieldTheme.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .frame(minHeight: 38)
                }

                HStack(spacing: 20) {
                    ForEach(0..<pinLength, id: \.self) { index in
                        let filled = index < enteredDigits.count
                        Circle()
                            .fill(filled ? ShieldTheme.emerald : Color.clear)
                            .frame(width: 16, height: 16)
                            .overlay(
                                Circle()
                                    .stroke(
                                        errorHint != nil ? ShieldTheme.danger : (filled ? ShieldTheme.emerald : Color.white.opacity(0.35)),
                                        lineWidth: 2
                                    )
                            )
                            .scaleEffect(filled ? 1.12 : 1.0)
                            .animation(.easeOut(duration: 0.14), value: filled)
                    }
                }
                .offset(x: shakeOffset)
                .padding(.vertical, 6)

                VStack(spacing: 16) {
                    keypadRow(["1", "2", "3"])
                    keypadRow(["4", "5", "6"])
                    keypadRow(["7", "8", "9"])
                    HStack(spacing: 24) {
                        if mode == .unlock && lockManager.isBiometricEnabled && lockManager.biometricLabel != nil {
                            Button {
                                lockManager.authenticateWithBiometrics()
                            } label: {
                                Image(systemName: lockManager.biometricIconName)
                                    .font(.system(size: 26, weight: .medium))
                                    .foregroundColor(ShieldTheme.emerald)
                                    .frame(width: 76, height: 76)
                            }
                        } else {
                            Color.clear.frame(width: 76, height: 76)
                        }

                        digitButton("0")

                        Button {
                            backspace()
                        } label: {
                            Image(systemName: "delete.left.fill")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundColor(enteredDigits.isEmpty ? Color.white.opacity(0.25) : .white)
                                .frame(width: 76, height: 76)
                        }
                        .disabled(enteredDigits.isEmpty)
                    }
                }
                .padding(.top, 8)

                Spacer()
            }
            .padding(.bottom, 20)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if mode == .unlock && !didTriggerAutoBiometric && lockManager.isBiometricEnabled {
                didTriggerAutoBiometric = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    lockManager.authenticateWithBiometrics()
                }
            }
        }
    }

    private var headerTitle: String {
        switch mode {
        case .unlock: return "Shield Browser đã khóa"
        case .setup: return "Đặt mật khẩu ứng dụng"
        case .change: return "Đổi mật khẩu"
        case .disable: return "Tắt khóa mật khẩu"
        }
    }

    private var stepSubtitle: String {
        if let err = errorHint {
            return err
        }
        switch mode {
        case .unlock:
            if lockManager.wipeOnFiveFailures && lockManager.failedAttempts > 0 {
                let left = max(1, 5 - lockManager.failedAttempts)
                return "Sai mật khẩu (còn \(left) lần trước khi xóa dữ liệu)"
            }
            return "Nhập mật khẩu 4 số để tiếp tục"
        case .setup:
            return firstNewPin.isEmpty ? "Nhập mật khẩu 4 số mới" : "Nhập lại mật khẩu 4 số để xác nhận"
        case .change:
            if !changeVerifiedCurrent {
                return "Nhập mật khẩu hiện tại"
            }
            return firstNewPin.isEmpty ? "Nhập mật khẩu 4 số mới" : "Xác nhận lại mật khẩu mới"
        case .disable:
            return "Nhập mật khẩu hiện tại để tắt khóa"
        }
    }

    private func keypadRow(_ digits: [String]) -> some View {
        HStack(spacing: 24) {
            ForEach(digits, id: \.self) { digit in
                digitButton(digit)
            }
        }
    }

    private func digitButton(_ digit: String) -> some View {
        Button {
            appendDigit(digit)
        } label: {
            Text(digit)
                .font(.system(size: 30, weight: .medium, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 76, height: 76)
                .background(ShieldTheme.cardDark)
                .clipShape(Circle())
                .overlay(
                    Circle().stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        }
    }

    private func appendDigit(_ digit: String) {
        guard enteredDigits.count < pinLength else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        errorHint = nil
        enteredDigits.append(digit)

        if enteredDigits.count == pinLength {
            let pin = enteredDigits
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                handleCompletedPin(pin)
            }
        }
    }

    private func backspace() {
        guard !enteredDigits.isEmpty else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        enteredDigits.removeLast()
    }

    private func handleCompletedPin(_ pin: String) {
        switch mode {
        case .unlock:
            let ok = lockManager.unlockWithPasscode(pin, onWipeTriggered: onWipeData)
            if ok {
                enteredDigits = ""
                onDismiss()
            } else {
                triggerError("Mật khẩu không đúng. Vui lòng thử lại.")
            }

        case .setup:
            if firstNewPin.isEmpty {
                firstNewPin = pin
                enteredDigits = ""
            } else if firstNewPin == pin {
                lockManager.setPasscode(pin)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onDismiss()
            } else {
                firstNewPin = ""
                triggerError("Mật khẩu xác nhận không khớp. Hãy nhập lại từ đầu.")
            }

        case .change:
            if !changeVerifiedCurrent {
                if lockManager.verifyPasscode(pin) {
                    changeVerifiedCurrent = true
                    enteredDigits = ""
                } else {
                    triggerError("Mật khẩu hiện tại không đúng.")
                }
            } else if firstNewPin.isEmpty {
                firstNewPin = pin
                enteredDigits = ""
            } else if firstNewPin == pin {
                lockManager.setPasscode(pin)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onDismiss()
            } else {
                firstNewPin = ""
                triggerError("Mật khẩu mới xác nhận không khớp. Hãy nhập lại.")
            }

        case .disable:
            if lockManager.verifyPasscode(pin) {
                lockManager.disablePasscode()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onDismiss()
            } else {
                triggerError("Mật khẩu hiện tại không đúng.")
            }
        }
    }

    private func triggerError(_ message: String) {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        errorHint = message
        enteredDigits = ""
        withAnimation(.default) { shakeOffset = -12 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.default) { shakeOffset = 12 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(.default) { shakeOffset = -8 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            withAnimation(.default) { shakeOffset = 0 }
        }
    }
}
