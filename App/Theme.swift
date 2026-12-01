import SwiftUI

enum IslandTheme {
    static let background = Color(hex: "0A1018")
    static let surface = Color(hex: "141E2A")
    static let raised = Color(hex: "1C2938")
    static let accent = Color(hex: "C3F5AE")
    static let secondary = Color(hex: "9CAEBF")
    static let warning = Color(hex: "F3C787")
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let number = UInt64(cleaned, radix: 16) ?? 0xC3F5AE
        self.init(red: Double((number >> 16) & 255) / 255,
                  green: Double((number >> 8) & 255) / 255, blue: Double(number & 255) / 255)
    }
}

struct RouteBadge: View {
    let name: String
    var color: String = "C3F5AE"
    var small = false
    var body: some View {
        Text(name).font(.system(size: small ? 15 : 30, weight: .bold, design: .rounded))
            .minimumScaleFactor(0.5).lineLimit(1)
            .frame(width: small ? 36 : 62, height: small ? 32 : 62)
            .foregroundStyle(.white)
            .background(Color(hex: color).opacity(0.24), in: RoundedRectangle(cornerRadius: small ? 10 : 18))
            .overlay(RoundedRectangle(cornerRadius: small ? 10 : 18).stroke(Color(hex: color).opacity(0.4), lineWidth: 1))
            .accessibilityLabel("Bus route \(name)")
    }
}

struct PrimaryButton: View {
    let title: String
    var icon: String = "arrow.right"
    var disabled = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) { Text(title); Image(systemName: icon) }
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 17)
                .background(disabled ? IslandTheme.raised : IslandTheme.accent, in: RoundedRectangle(cornerRadius: 18))
                .foregroundStyle(disabled ? IslandTheme.secondary : IslandTheme.background)
        }.buttonStyle(.plain).disabled(disabled)
    }
}

func labelSymbol(_ label: String) -> String {
    switch label.lowercased() {
    case "home": return "house.fill"
    case "school": return "graduationcap.fill"
    case "work": return "briefcase.fill"
    default: return "bookmark.fill"
    }
}

struct NoticeView: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(.caption).foregroundStyle(IslandTheme.warning)
            .fixedSize(horizontal: false, vertical: true)
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(IslandTheme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }
}
