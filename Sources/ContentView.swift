import Combine
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var manager = BrowserManager()
    @StateObject private var lockManager = AppLockManager()
    @State private var isShowingShieldSheet = false
    @State private var isShowingTabsSheet = false

    private let vpnRefreshTimer = Timer.publish(every: 2.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            ShieldTheme.bgDark
                .ignoresSafeArea()

            ActiveTabWorkspaceView(
                manager: manager,
                tab: manager.activeTab,
                onOpenShieldSheet: { isShowingShieldSheet = true },
                onOpenTabsSheet: { isShowingTabsSheet = true }
            )

            if let toast = manager.statusToast {
                VStack {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(ShieldTheme.surfaceDark.opacity(0.95))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(ShieldTheme.emerald.opacity(0.5), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.45), radius: 10, y: 4)
                        .padding(.top, 12)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if lockManager.isPrivacyCoverVisible && !lockManager.isLocked {
                ZStack {
                    ShieldTheme.bgDark.ignoresSafeArea()
                    VStack(spacing: 14) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 52, weight: .bold))
                            .foregroundColor(ShieldTheme.emerald)
                        Text("Shield Browser")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .transition(.opacity)
            }

            if lockManager.isLocked {
                LockScreenView(
                    mode: .unlock,
                    lockManager: lockManager,
                    onWipeData: { manager.nukeAllData() },
                    onDismiss: {}
                )
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.22), value: manager.statusToast)
        .animation(.easeOut(duration: 0.2), value: lockManager.isLocked)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isShowingShieldSheet) {
            ShieldControlSheet(manager: manager, lockManager: lockManager)
        }
        .sheet(isPresented: $isShowingTabsSheet) {
            TabSwitcherSheet(manager: manager)
        }
        .onReceive(vpnRefreshTimer) { _ in
            manager.refreshVPNStatus()
        }
        .onChange(of: scenePhase) { newPhase in
            switch newPhase {
            case .active:
                manager.refreshVPNStatus()
                lockManager.handleSceneActive()
            case .inactive:
                lockManager.handleSceneInactive()
            case .background:
                if lockManager.isPasscodeEnabled {
                    isShowingShieldSheet = false
                    isShowingTabsSheet = false
                }
                lockManager.handleSceneBackground()
            @unknown default:
                break
            }
        }
    }
}

private struct ActiveTabWorkspaceView: View {
    @ObservedObject var manager: BrowserManager
    @ObservedObject var tab: BrowserTab
    let onOpenShieldSheet: () -> Void
    let onOpenTabsSheet: () -> Void

    @State private var addressText: String = ""
    @FocusState private var isAddressFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if !tab.isHomePage && tab.isLoading && tab.estimatedProgress < 1.0 {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [ShieldTheme.emerald, ShieldTheme.cyan],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * CGFloat(max(0.05, tab.estimatedProgress)), height: 2.5)
                    .animation(.easeOut(duration: 0.2), value: tab.estimatedProgress)
                }
                .frame(height: 2.5)
            }

            ZStack {
                if tab.isHomePage {
                    HomePageView(
                        manager: manager,
                        onOpenShieldSheet: onOpenShieldSheet,
                        onSubmitInput: { input in
                            isAddressFocused = false
                            manager.openInput(input)
                        }
                    )
                } else {
                    WebViewHost(webView: tab.webView)
                        .id("\(tab.id.uuidString)-\(manager.webViewReloadToken.uuidString)")
                }

                if let errorMessage = tab.errorMessage, !tab.isHomePage {
                    errorOverlay(message: errorMessage)
                }
            }

            Divider()
                .background(Color.white.opacity(0.1))

            VStack(spacing: 6) {
                addressBar
                actionToolbar
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .background(ShieldTheme.bgDark)
        }
        .onAppear {
            syncAddressText()
        }
        .onChange(of: tab.id) { _ in
            syncAddressText()
        }
        .onChange(of: tab.urlString) { _ in
            if !isAddressFocused {
                syncAddressText()
            }
        }
        .onChange(of: tab.isHomePage) { _ in
            if !isAddressFocused {
                syncAddressText()
            }
        }
        .onChange(of: isAddressFocused) { focused in
            if focused {
                addressText = tab.isHomePage ? "" : tab.urlString
            } else {
                syncAddressText()
            }
        }
    }

    private func syncAddressText() {
        addressText = tab.isHomePage ? "" : URLInputResolver.displayHost(for: tab.urlString)
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            Button(action: onOpenShieldSheet) {
                Image(systemName: manager.isProtectedConnection ? "checkmark.shield.fill" : "shield.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(manager.isProtectedConnection ? ShieldTheme.emerald : ShieldTheme.amber)
                    .frame(width: 28, height: 28)
            }

            TextField("Tìm kiếm hoặc nhập địa chỉ web...", text: $addressText)
                .font(.system(size: 14))
                .foregroundColor(.white)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .submitLabel(.go)
                .focused($isAddressFocused)
                .onSubmit {
                    let q = addressText.trimmingCharacters(in: .whitespacesAndNewlines)
                    isAddressFocused = false
                    guard !q.isEmpty else { return }
                    manager.openInput(q)
                }

            if isAddressFocused && !addressText.isEmpty {
                Button {
                    addressText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            } else if !tab.isHomePage {
                Button {
                    if tab.isLoading {
                        tab.stopLoading()
                    } else {
                        tab.reload()
                    }
                } label: {
                    Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.8))
                        .frame(width: 26, height: 26)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(ShieldTheme.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isAddressFocused ? ShieldTheme.emerald : Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var actionToolbar: some View {
        HStack {
            Button {
                isAddressFocused = false
                tab.goBack()
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .disabled(!tab.canGoBack && tab.isHomePage)
            .foregroundColor((!tab.canGoBack && tab.isHomePage) ? Color.white.opacity(0.28) : .white)

            Button {
                isAddressFocused = false
                tab.goForward()
            } label: {
                Image(systemName: "chevron.forward")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .disabled(!tab.canGoForward)
            .foregroundColor(!tab.canGoForward ? Color.white.opacity(0.28) : .white)

            Button {
                isAddressFocused = false
                tab.goHome()
            } label: {
                Image(systemName: "house")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }

            Button {
                isAddressFocused = false
                manager.toggleBookmarkForCurrentPage()
            } label: {
                Image(systemName: manager.isCurrentPageBookmarked ? "star.fill" : "star")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(manager.isCurrentPageBookmarked ? ShieldTheme.amber : .white)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }

            Button {
                isAddressFocused = false
                onOpenTabsSheet()
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.white, lineWidth: 1.6)
                        .frame(width: 22, height: 22)
                    Text("\(manager.tabs.count)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity, minHeight: 36)
            }

            Button {
                isAddressFocused = false
                manager.nukeAllData()
            } label: {
                Image(systemName: "flame.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(ShieldTheme.danger)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
        }
    }

    private func errorOverlay(message: String) -> some View {
        ZStack {
            ShieldTheme.bgDark
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 48))
                    .foregroundColor(ShieldTheme.amber)

                Text("Không thể truy cập trang web")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)

                Text(message)
                    .font(.system(size: 13))
                    .foregroundColor(Color.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                HStack(spacing: 12) {
                    Button {
                        tab.reload()
                    } label: {
                        Text("Thử lại")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 11)
                            .background(ShieldTheme.surfaceDark)
                            .clipShape(Capsule())
                    }

                    Button(action: onOpenShieldSheet) {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.shield.fill")
                            Text("Bật VPN / Proxy")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 11)
                        .background(
                            LinearGradient(
                                colors: [ShieldTheme.emerald, ShieldTheme.cyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(Capsule())
                    }
                }
            }
        }
    }
}
