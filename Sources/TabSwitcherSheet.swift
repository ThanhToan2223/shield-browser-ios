import SwiftUI

struct TabSwitcherSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var manager: BrowserManager

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(manager.tabs) { tab in
                        TabCardView(
                            tab: tab,
                            isActive: tab.id == manager.activeTabID,
                            onSelect: {
                                manager.selectTab(tab)
                                dismiss()
                            },
                            onClose: {
                                manager.closeTab(tab)
                            }
                        )
                    }
                }
                .padding(16)
            }
            .background(ShieldTheme.bgDark.ignoresSafeArea())
            .navigationTitle("Các Tab (\(manager.tabs.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Đóng hết") {
                        manager.closeAllTabs()
                        dismiss()
                    }
                    .foregroundColor(ShieldTheme.danger)
                }

                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        manager.addNewTab(andActivate: true)
                        dismiss()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                    }

                    Button("Xong") {
                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
    }
}

private struct TabCardView: View {
    @ObservedObject var tab: BrowserTab
    let isActive: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: tab.isHomePage ? "house.fill" : "globe")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(ShieldTheme.emerald)

                Text(tab.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(Color.white.opacity(0.55))
                }
            }

            Spacer()

            Text(tab.isHomePage ? "Trang chủ truy cập nhanh" : URLInputResolver.displayHost(for: tab.urlString))
                .font(.system(size: 11))
                .foregroundColor(Color.white.opacity(0.6))
                .lineLimit(2)
        }
        .padding(12)
        .frame(height: 116)
        .background(ShieldTheme.cardDark)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isActive ? ShieldTheme.emerald : Color.white.opacity(0.1), lineWidth: isActive ? 2 : 1)
        )
        .onTapGesture(perform: onSelect)
    }
}
