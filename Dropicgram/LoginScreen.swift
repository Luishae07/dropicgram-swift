import SwiftUI

struct LoginScreen: View {
    @State private var mode: LoginMode = .login
    @State private var username = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var error: String?
    @State private var busy = false
    var onSuccess: (User) -> Void

    enum LoginMode { case login, register }

    var body: some View {
        ZStack {
            LG.background.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                Text("Dropicgram")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .foregroundStyle(LG.gradient)
                Text("Share photos and moments with the world")
                    .font(.system(size: 15))
                    .foregroundStyle(LG.textSecondary)
                    .padding(.top, 6)
                    .padding(.bottom, 32)

                HStack(spacing: 8) {
                    tabButton("Log in", .login)
                    tabButton("Sign up", .register)
                }
                .padding(4)
                .background(Capsule().fill(.ultraThinMaterial))
                .padding(.horizontal, 40)
                .padding(.bottom, 24)

                VStack(spacing: 12) {
                    if mode == .register {
                        GlassField(placeholder: "Display name", text: $displayName, autocapitalize: .words)
                    }
                    GlassField(placeholder: "Username", text: $username)
                    GlassField(placeholder: "Password", text: $password, isSecure: true)

                    if let error {
                        Text(error)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.red)
                    }

                    GlassButton(title: busy ? "Please wait…" : (mode == .login ? "Log in" : "Create account"), prominent: true) {
                        submit()
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 28)
                Spacer()
            }
        }
    }

    private func tabButton(_ title: String, _ m: LoginMode) -> some View {
        Button {
            withAnimation(.snappy) { mode = m; error = nil }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(mode == m ? .white : LG.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    mode == m ? AnyShapeStyle(LG.gradient) : AnyShapeStyle(.clear)
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func submit() {
        guard !username.isEmpty, !password.isEmpty else {
            error = "Username and password required"; return
        }
        busy = true; error = nil
        Task {
            do {
                let path = mode == .login ? "/api/auth/login" : "/api/auth/register"
                var body: [String: String] = [
                    "username": username, "password": password
                ]
                if mode == .register { body["display_name"] = displayName.isEmpty ? username : displayName }
                let data = try JSONSerialization.data(withJSONObject: body)
                let auth: AuthResponse = try await API.request(path, method: "POST", body: data)
                APIConfig.token = auth.token
                await MainActor.run { onSuccess(auth.user) }
            } catch let err {
                await MainActor.run {
                    error = err.localizedDescription
                    busy = false
                }
            }
        }
    }
}
