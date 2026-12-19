import Combine
import CryptoKit
import Foundation
import LocalAuthentication
import Security
import UIKit

@MainActor
final class AppLockManager: ObservableObject {
    @Published var isPasscodeEnabled: Bool = false
    @Published var isBiometricEnabled: Bool = true
    @Published var wipeOnFiveFailures: Bool = false
    @Published var isLocked: Bool = false
    @Published var isPrivacyCoverVisible: Bool = false
    @Published var failedAttempts: Int = 0

    private let service = "com.thanhtoan.shieldbrowser.applock"
    private let account = "passcode_sha256"
    private let biometricKey = "shield_lock_biometric_v1"
    private let wipeKey = "shield_lock_wipe_v1"

    var biometricLabel: String? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return nil
        }
        switch context.biometryType {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "Touch ID"
        default:
            return nil
        }
    }

    var biometricIconName: String {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return "lock.fill"
        }
        return context.biometryType == .touchID ? "touchid" : "faceid"
    }

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: biometricKey) != nil {
            isBiometricEnabled = defaults.bool(forKey: biometricKey)
        }
        if defaults.object(forKey: wipeKey) != nil {
            wipeOnFiveFailures = defaults.bool(forKey: wipeKey)
        }
        isPasscodeEnabled = (readHashFromKeychain() != nil)
        isLocked = isPasscodeEnabled
    }

    func setPasscode(_ pin: String) {
        let hashed = sha256(pin)
        if saveHashToKeychain(hashed) {
            isPasscodeEnabled = true
            isLocked = false
            failedAttempts = 0
        }
    }

    func disablePasscode() {
        deleteHashFromKeychain()
        isPasscodeEnabled = false
        isLocked = false
        isPrivacyCoverVisible = false
        failedAttempts = 0
    }

    func verifyPasscode(_ pin: String) -> Bool {
        guard let stored = readHashFromKeychain() else { return true }
        return sha256(pin) == stored
    }

    func unlockWithPasscode(_ pin: String, onWipeTriggered: () -> Void) -> Bool {
        if verifyPasscode(pin) {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            failedAttempts = 0
            isLocked = false
            isPrivacyCoverVisible = false
            return true
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            failedAttempts += 1
            if wipeOnFiveFailures && failedAttempts >= 5 {
                failedAttempts = 0
                onWipeTriggered()
            }
            return false
        }
    }

    func authenticateWithBiometrics() {
        guard isPasscodeEnabled, isLocked, isBiometricEnabled else { return }
        let context = LAContext()
        context.localizedCancelTitle = "Nhập mật khẩu"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return
        }
        context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: "Mở khóa Shield Browser"
        ) { [weak self] success, _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if success {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    self.failedAttempts = 0
                    self.isLocked = false
                    self.isPrivacyCoverVisible = false
                }
            }
        }
    }

    func handleSceneInactive() {
        if isPasscodeEnabled {
            isPrivacyCoverVisible = true
        }
    }

    func handleSceneBackground() {
        if isPasscodeEnabled {
            isPrivacyCoverVisible = true
            isLocked = true
        }
    }

    func handleSceneActive() {
        if !isPasscodeEnabled {
            isPrivacyCoverVisible = false
            isLocked = false
        } else if !isLocked {
            isPrivacyCoverVisible = false
        }
    }

    func setBiometricEnabled(_ enabled: Bool) {
        isBiometricEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: biometricKey)
    }

    func setWipeOnFiveFailures(_ enabled: Bool) {
        wipeOnFiveFailures = enabled
        UserDefaults.standard.set(enabled, forKey: wipeKey)
    }

    private func sha256(_ input: String) -> String {
        let salted = "shieldbrowser.v1.\(input)"
        let digest = SHA256.hash(data: Data(salted.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func saveHashToKeychain(_ hash: String) -> Bool {
        deleteHashFromKeychain()
        guard let data = hash.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    private func readHashFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func deleteHashFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
