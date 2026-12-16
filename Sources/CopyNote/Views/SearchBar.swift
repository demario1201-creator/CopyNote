import SwiftUI

/// 关键字搜索栏：支持外部传入 FocusState，实现全局热键唤出后自动聚焦。
struct SearchBar: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(AppStrings.Search.placeholder, text: $text)
                .textFieldStyle(.plain)
                .submitLabel(.search)
                .focused(isFocused)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityLabel(AppStrings.A11y.searchField)
    }
}
