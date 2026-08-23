import SwiftUI

// Liquid Glass theme for Dropicgram
enum LG {
    static let accent = Color(red: 0.37, green: 0.48, blue: 1.0)
    static let accent2 = Color(red: 0.63, green: 0.42, blue: 1.0)
    static let background = Color(red: 0.043, green: 0.047, blue: 0.063)
    static let textPrimary = Color(red: 0.93, green: 0.94, blue: 0.96)
    static let textSecondary = Color(red: 0.60, green: 0.64, blue: 0.71)

    static let gradient = LinearGradient(
        colors: [accent, accent2],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// Liquid Glass surface: glassEffect on iOS 26+, material fallback on older
extension View {
    @ViewBuilder
    func glassSurface(radius: CGFloat = 22) -> some View {
        if #available(iOS 26.0, *) {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.8)
                )
        } else {
            self.background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.12), .white.opacity(0.02)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
        }
    }
}

// Glass card — the core Liquid Glass surface
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(14)
            .glassSurface(radius: cornerRadius)
    }
}

// Glass button with gradient
struct GlassButton: View {
    var title: String
    var systemImage: String? = nil
    var prominent = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(prominent ? .white : LG.textPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background {
                Capsule().fill(prominent ? AnyShapeStyle(LG.gradient) : AnyShapeStyle(.ultraThinMaterial))
            }
            .overlay(
                Capsule().strokeBorder(.white.opacity(prominent ? 0.25 : 0.14), lineWidth: 1)
            )
            .shadow(color: prominent ? LG.accent.opacity(0.4) : .clear, radius: 12, y: 4)
        }
        .buttonStyle(.plain)
    }
}

// Glass text field
struct GlassField: View {
    var placeholder: String
    @Binding var text: String
    var isSecure = false
    var autocapitalize: TextInputAutocapitalization = .never

    var body: some View {
        Group {
            if isSecure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
                    .textInputAutocapitalization(autocapitalize)
            }
        }
        .font(.system(size: 16))
        .foregroundStyle(LG.textPrimary)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 1)
        )
    }
}

// Gradient circle avatar
struct LGAvatar: View {
    var avatarURL: String?
    var name: String
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let url = API.assetURL(avatarURL) {
                AsyncImage(url: url) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFill()
                    } else {
                        initial
                    }
                }
            } else {
                initial
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.2), lineWidth: 1.5))
    }

    private var initial: some View {
        ZStack {
            Circle().fill(LG.gradient)
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(.white)
        }
    }
}

// Time ago helper
func timeAgo(_ iso: String) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    formatter.timeZone = TimeZone(abbreviation: "UTC")
    guard let d = formatter.date(from: iso) else { return "" }
    let sec = Int(Date().timeIntervalSince(d))
    if sec < 60 { return "now" }
    if sec < 3600 { return "\(sec/60)m" }
    if sec < 86400 { return "\(sec/3600)h" }
    if sec < 604800 { return "\(sec/86400)d" }
    let f = DateFormatter()
    f.dateFormat = "MMM d"
    return f.string(from: d)
}
