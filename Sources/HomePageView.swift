import SwiftUI

struct HomePageView: View {
    @ObservedObject var manager: BrowserManager
    let onOpenShieldSheet: () -> Void
    let onSubmitInput: (String) -> Void

    @State private var searchText: String = ""
    @State private var isAddingBookmark = false
    @State private var newBookmarkTitle = ""
    @State private var newBookmarkURL = ""

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                // Brand + live VPN status hero card
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: manager.isProtectedConnection
                                            ? [ShieldTheme.emerald, ShieldTheme.cyan]
                                            : [ShieldTheme.amber, Color.orange],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 46, height: 46)

                            Image(systemName: manager.isProtectedConnection ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Shield Browser")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)

                            Text(connectionStatusText)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(manager.isProtectedConnection ? ShieldTheme.emerald : ShieldTheme.amber)
                        }

                        Spacer()

                        Button {
                            onOpenShieldSheet()
                        } label: {
                            Text(manager.isProtectedConnection ? "Quản lý" : "Bật VPN")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(manager.isProtectedConnection ? ShieldTheme.surfaceDark : ShieldTheme.emerald)
                                .clipShape(Capsule())
                        }
                    }

                    HStack(spacing: 8) {
                        statusChip(
                            icon: "hand.raised.fill",
                            label: manager.adBlockEnabled ? "Chặn QC: Bật" : "Chặn QC: Tắt",
                            active: manager.adBlockEnabled
                        )
                        statusChip(
                            icon: "eye.slash.fill",
                            label: manager.isPrivateMode ? "Ẩn danh" : "Thường",
                            active: manager.isPrivateMode
                        )
                        statusChip(
                            icon: "bolt.shield.fill",
                            label: manager.proxySettings.isActivelyConfigured ? "Proxy: Bật" : "WARP Ready",
                            active: manager.isProtectedConnection
                        )
                    }
                }
                .padding(16)
                .background(ShieldTheme.cardDark)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

                // Big search / URL entry bar
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)

                    TextField("Nhập địa chỉ web hoặc tìm kiếm...", text: $searchText)
                        .foregroundColor(.white)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .submitLabel(.go)
                        .onSubmit {
                            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !q.isEmpty else { return }
                            onSubmitInput(q)
                            searchText = ""
                        }

                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(ShieldTheme.cardDark)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(ShieldTheme.emerald.opacity(0.35), lineWidth: 1)
                )

                // Quick WARP action strip
                HStack(spacing: 10) {
                    Button {
                        manager.openWarpApp()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.fill")
                                .foregroundColor(ShieldTheme.cyan)
                            Text("Mở 1.1.1.1 WARP")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(ShieldTheme.cardDark)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button {
                        onOpenShieldSheet()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "network.badge.shield.half.filled")
                                .foregroundColor(ShieldTheme.emerald)
                            Text("Cấu hình Proxy")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(ShieldTheme.cardDark)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }

                // Quick Access Bookmarks
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Truy cập nhanh")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Button {
                            isAddingBookmark = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                Text("Thêm web")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(ShieldTheme.emerald)
                        }
                    }

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(manager.bookmarks) { item in
                            Button {
                                onSubmitInput(item.urlString)
                            } label: {
                                VStack(spacing: 8) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .fill(ShieldTheme.cardDark)
                                            .frame(width: 56, height: 56)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                            )
                                        Image(systemName: item.iconName)
                                            .font(.system(size: 22, weight: .semibold))
                                            .foregroundColor(ShieldTheme.emerald)
                                    }

                                    Text(item.title)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(Color.white.opacity(0.88))
                                        .lineLimit(1)
                                }
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    manager.removeBookmark(item)
                                } label: {
                                    Label("Xóa dấu trang", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(ShieldTheme.bgDark)
        .sheet(isPresented: $isAddingBookmark) {
            NavigationView {
                Form {
                    Section(header: Text("Thêm trang web truy cập nhanh")) {
                        TextField("Tên hiển thị (ví dụ: Báo Mới)", text: $newBookmarkTitle)
                        TextField("Địa chỉ web (ví dụ: example.com)", text: $newBookmarkURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                    }
                    Section {
                        Button("Lưu vào Trang chủ") {
                            let urlClean = newBookmarkURL.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !urlClean.isEmpty else { return }
                            manager.addBookmark(title: newBookmarkTitle, urlString: urlClean)
                            newBookmarkTitle = ""
                            newBookmarkURL = ""
                            isAddingBookmark = false
                        }
                        .disabled(newBookmarkURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .navigationTitle("Thêm dấu trang")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Hủy") { isAddingBookmark = false }
                    }
                }
            }
            .navigationViewStyle(.stack)
        }
    }

    private var connectionStatusText: String {
        if manager.isSystemVPNActive && manager.proxySettings.isActivelyConfigured {
            return "VPN Hệ thống + Proxy Trong App đang bật"
        } else if manager.isSystemVPNActive {
            return "VPN Hệ thống đang hoạt động (Đã bảo vệ)"
        } else if manager.proxySettings.isActivelyConfigured {
            return "Proxy \(manager.proxySettings.protocolType.rawValue) trong app đang bật"
        } else {
            return "VPN đang tắt — Bấm Bật VPN để vượt chặn"
        }
    }

    private func statusChip(icon: String, label: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundColor(active ? ShieldTheme.emerald : Color.white.opacity(0.65))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(active ? ShieldTheme.emerald.opacity(0.14) : Color.white.opacity(0.06))
        .clipShape(Capsule())
    }
}
