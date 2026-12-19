import SwiftUI

struct ShieldControlSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var manager: BrowserManager
    @ObservedObject var lockManager: AppLockManager

    @State private var passcodeMode: PasscodeFlowMode?
    @State private var proxyEnabled: Bool = false
    @State private var proxyProtocol: ProxyProtocolType = .socks5
    @State private var proxyHost: String = ""
    @State private var proxyPort: String = "1080"
    @State private var proxyUser: String = ""
    @State private var proxyPass: String = ""

    private var supportsInAppProxy: Bool {
        if #available(iOS 17.0, *) { return true }
        return false
    }

    var body: some View {
        NavigationView {
            Form {
                Section(
                    header: Text("VPN hệ thống & 1.1.1.1 WARP"),
                    footer: Text("Mẹo 1 chạm: Trong app Phím tắt (Shortcuts) trên iPhone, tạo 1 phím tắt tên \"WARP\" chọn hành động bật/tắt 1.1.1.1 WARP để nút \"Chạy Shortcut WARP\" bật VPN ngay lập tức.")
                ) {
                    HStack {
                        Image(systemName: manager.isSystemVPNActive ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                            .foregroundColor(manager.isSystemVPNActive ? ShieldTheme.emerald : ShieldTheme.amber)
                            .font(.system(size: 20))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(manager.isSystemVPNActive ? "VPN đang BẬT" : "VPN đang TẮT")
                                .font(.headline)
                            Text(manager.isSystemVPNActive ? "Kết nối đang đi qua đường hầm VPN." : "Bật 1.1.1.1 WARP để truy cập các web bị chặn.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button("Làm mới") {
                            manager.refreshVPNStatus()
                        }
                        .font(.caption.bold())
                    }

                    Button {
                        manager.openWarpApp()
                    } label: {
                        Label("Mở nhanh app 1.1.1.1 WARP", systemImage: "bolt.shield.fill")
                    }

                    Button {
                        manager.runWarpShortcut()
                    } label: {
                        Label("Chạy Shortcut \"WARP\" (1 chạm)", systemImage: "wand.and.stars")
                    }

                    Button {
                        dismiss()
                        manager.openInput("https://1.1.1.1/help")
                    } label: {
                        Label("Kiểm tra kết nối WARP / DNS (1.1.1.1/help)", systemImage: "checkmark.circle")
                    }
                }

                Section(
                    header: Text("Proxy tích hợp trong app (iOS 17+)"),
                    footer: Text(supportsInAppProxy
                        ? "Định tuyến riêng trình duyệt này qua máy chủ SOCKS5 hoặc HTTP Proxy mà không cần cài VPN hệ thống."
                        : "Thiết bị cần iOS 17.0 trở lên để dùng Proxy tích hợp trong app. Hãy dùng 1.1.1.1 WARP ở mục trên.")
                ) {
                    Toggle("Bật Proxy trong app", isOn: $proxyEnabled)
                        .disabled(!supportsInAppProxy)

                    if supportsInAppProxy {
                        Picker("Giao thức", selection: $proxyProtocol) {
                            ForEach(ProxyProtocolType.allCases) { proto in
                                Text(proto.rawValue).tag(proto)
                            }
                        }
                        .pickerStyle(.segmented)

                        TextField("IP / Host (ví dụ: 1.2.3.4)", text: $proxyHost)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)

                        TextField("Cổng / Port (ví dụ: 1080 hoặc 8080)", text: $proxyPort)
                            .keyboardType(.numberPad)

                        TextField("Tên đăng nhập (nếu có)", text: $proxyUser)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)

                        SecureField("Mật khẩu (nếu có)", text: $proxyPass)

                        Button {
                            manager.proxySettings = ProxySettings(
                                isEnabled: proxyEnabled,
                                protocolType: proxyProtocol,
                                host: proxyHost,
                                port: proxyPort,
                                username: proxyUser,
                                password: proxyPass
                            )
                            let msg = manager.proxySettings.isActivelyConfigured
                                ? "Đã bật Proxy \(proxyProtocol.rawValue): \(proxyHost):\(proxyPort)"
                                : "Đã tắt Proxy trong app."
                            manager.applySettingsAndRebuildTabs(toast: msg)
                            dismiss()
                        } label: {
                            HStack {
                                Spacer()
                                Text("Lưu & Áp dụng Proxy")
                                    .fontWeight(.bold)
                                Spacer()
                            }
                        }
                    }
                }

                Section(header: Text("Chặn quảng cáo & Quyền riêng tư")) {
                    Toggle("Chặn quảng cáo & Pop-up (WebKit)", isOn: Binding(
                        get: { manager.adBlockEnabled },
                        set: { newVal in
                            manager.adBlockEnabled = newVal
                            manager.applySettingsAndRebuildTabs(toast: newVal ? "Đã bật Chặn quảng cáo" : "Đã tắt Chặn quảng cáo")
                        }
                    ))

                    Toggle("Chế độ Ẩn danh (Không lưu Cookie)", isOn: Binding(
                        get: { manager.isPrivateMode },
                        set: { newVal in
                            manager.isPrivateMode = newVal
                            manager.applySettingsAndRebuildTabs(toast: newVal ? "Đã bật Chế độ Ẩn danh" : "Đã tắt Chế độ Ẩn danh")
                        }
                    ))

                    Toggle("Giao diện Máy tính (Desktop)", isOn: Binding(
                        get: { manager.desktopMode },
                        set: { newVal in
                            manager.desktopMode = newVal
                            manager.applySettingsAndRebuildTabs(toast: newVal ? "Đang dùng chế độ Máy tính" : "Đang dùng chế độ iPhone")
                        }
                    ))

                    Picker("Công cụ tìm kiếm", selection: Binding(
                        get: { manager.searchEngine },
                        set: { newVal in
                            manager.searchEngine = newVal
                            manager.applySettingsAndRebuildTabs()
                        }
                    )) {
                        ForEach(SearchEngine.allCases) { engine in
                            Text(engine.rawValue).tag(engine)
                        }
                    }
                }

                Section(
                    header: Text("Khóa ứng dụng (Mật khẩu & Face ID)"),
                    footer: Text("Khi bật khóa, ứng dụng tự ẩn màn hình khi chuyển sang đa nhiệm và yêu cầu mật khẩu 4 số hoặc Face ID mỗi lần mở lại.")
                ) {
                    HStack {
                        Image(systemName: lockManager.isPasscodeEnabled ? "lock.shield.fill" : "lock.open.fill")
                            .foregroundColor(lockManager.isPasscodeEnabled ? ShieldTheme.emerald : .secondary)
                        Text(lockManager.isPasscodeEnabled ? "Khóa mật khẩu: Đang BẬT" : "Khóa mật khẩu: Chưa bật")
                            .fontWeight(.semibold)
                    }

                    if !lockManager.isPasscodeEnabled {
                        Button {
                            passcodeMode = .setup
                        } label: {
                            Label("Đặt mật khẩu 4 số cho app", systemImage: "key.fill")
                        }
                    } else {
                        Button {
                            passcodeMode = .change
                        } label: {
                            Label("Đổi mật khẩu 4 số", systemImage: "arrow.triangle.2.circlepath")
                        }

                        if let bioName = lockManager.biometricLabel {
                            Toggle("Mở khóa bằng \(bioName)", isOn: Binding(
                                get: { lockManager.isBiometricEnabled },
                                set: { lockManager.setBiometricEnabled($0) }
                            ))
                        }

                        Toggle("Tự xóa tab & cache nếu nhập sai 5 lần", isOn: Binding(
                            get: { lockManager.wipeOnFiveFailures },
                            set: { lockManager.setWipeOnFiveFailures($0) }
                        ))

                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                lockManager.isLocked = true
                                lockManager.isPrivacyCoverVisible = true
                            }
                        } label: {
                            Label("Khóa ứng dụng ngay (Test nhanh)", systemImage: "lock.fill")
                        }

                        Button(role: .destructive) {
                            passcodeMode = .disable
                        } label: {
                            Label("Tắt khóa mật khẩu", systemImage: "lock.slash.fill")
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        manager.nukeAllData()
                        dismiss()
                    } label: {
                        Label("Xóa sạch tất cả Tab, Cookie & Cache", systemImage: "flame.fill")
                    }
                }
            }
            .navigationTitle("VPN & Quyền riêng tư")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") { dismiss() }
                }
            }
            .sheet(item: $passcodeMode) { mode in
                LockScreenView(
                    mode: mode,
                    lockManager: lockManager,
                    onWipeData: { manager.nukeAllData() },
                    onDismiss: {
                        passcodeMode = nil
                        if mode == .setup && lockManager.isPasscodeEnabled {
                            manager.showToast("Đã bật khóa mật khẩu 4 số!")
                        } else if mode == .disable && !lockManager.isPasscodeEnabled {
                            manager.showToast("Đã tắt khóa mật khẩu.")
                        }
                    }
                )
            }
            .onAppear {
                manager.refreshVPNStatus()
                proxyEnabled = manager.proxySettings.isEnabled
                proxyProtocol = manager.proxySettings.protocolType
                proxyHost = manager.proxySettings.host
                proxyPort = manager.proxySettings.port
                proxyUser = manager.proxySettings.username
                proxyPass = manager.proxySettings.password
            }
        }
        .navigationViewStyle(.stack)
    }
}
