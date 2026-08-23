import SwiftUI

@main
struct DropicgramApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @State private var user: User?
    @State private var toast: String?
    @State private var restoring = true

    var body: some View {
        Group {
            if restoring {
                ZStack {
                    LG.background.ignoresSafeArea()
                    ProgressView().tint(LG.accent)
                }
            } else if let user {
                MainTabView(user: user) {
                    WSClient.shared.disconnect()
                    APIConfig.clearSession()
                    self.user = nil
                }
            } else {
                LoginScreen { user = $0 }
            }
        }
        .task { await restoreSession() }
        .onChange(of: user != nil) { _, loggedIn in
            if loggedIn {
                WSClient.shared.onEvent = { [self] event in
                    switch event {
                    case .notification:
                        toast = "🔔 New notification"
                    case .dm(let sender, let body):
                        toast = "📩 \(sender): \(body)"
                    case .typing:
                        break
                    }
                }
                WSClient.shared.connect()
            }
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(.ultraThinMaterial))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            withAnimation { self.toast = nil }
                        }
                    }
            }
        }
        .animation(.snappy, value: toast)
    }

    private func restoreSession() async {
        defer { restoring = false }
        guard APIConfig.hasToken else { return }
        do {
            struct MeResponse: Codable { let user: User }
            let me: MeResponse = try await API.request("/api/auth/me")
            await MainActor.run { user = me.user }
        } catch {
            APIConfig.clearSession()
        }
    }
}

struct MainTabView: View {
    let user: User
    var onLogout: () -> Void
    @State private var path = NavigationPath()

    var body: some View {
        TabView {
            NavigationStack(path: $path) {
                FeedScreen { username in
                    path.append(username)
                }
                .navigationDestination(for: String.self) { username in
                    ProfileScreen(username: username)
                }
                .navigationTitle("Home")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task {
                                _ = try? await API.request("/api/auth/logout", method: "POST", body: nil) as EmptyResponse
                                APIConfig.token = nil
                                onLogout()
                            }
                        } label: {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
            }
            .tabItem { Label("Home", systemImage: "house.fill") }

            NavigationStack {
                ExploreScreen()
            }
            .tabItem { Label("Explore", systemImage: "safari.fill") }

            NavigationStack {
                ProfileScreen(username: user.username, isSelf: true)
            }
            .tabItem { Label("Me", systemImage: "person.fill") }

            NavigationStack {
                StoriesScreen()
            }
            .tabItem { Label("Stories", systemImage: "camera.fill") }

            NavigationStack {
                DMsScreen()
            }
            .tabItem { Label("DMs", systemImage: "bubble.left.and.bubble.right.fill") }

            NavigationStack {
                NotificationsScreen()
            }
            .tabItem { Label("Alerts", systemImage: "bell.fill") }

            NavigationStack {
                SettingsScreen(user: user) {
                    WSClient.shared.disconnect()
                    APIConfig.clearSession()
                    self.user = nil
                }
            }
            .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .tint(LG.accent)
        .preferredColorScheme(.dark)
    }
}

struct EmptyResponse: Decodable {}

struct NotificationsScreen: View {
    @State private var items: [NotificationItem] = []

    var body: some View {
        List(items) { n in
            HStack(spacing: 10) {
                LGAvatar(avatarURL: n.actor.avatar, name: n.actor.display_name, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text("**\(n.actor.display_name)** \(n.label)")
                        .font(.system(size: 14))
                        .foregroundStyle(LG.textPrimary)
                    Text(timeAgo(n.created_at))
                        .font(.system(size: 11))
                        .foregroundStyle(LG.textSecondary)
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparatorTint(n.read ? .clear : LG.accent.opacity(0.4))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(LG.background.ignoresSafeArea())
        .navigationTitle("Notifications")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Mark all read") {
                    Task {
                        do {
                            struct Resp: Codable { let ok: Bool? }
                            let _: Resp = try await API.request("/api/notifications/read-all", method: "POST", body: nil)
                            await load()
                        } catch {}
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            let resp: NotificationsResponse = try await API.request("/api/notifications")
            await MainActor.run { items = resp.notifications }
        } catch {}
    }
}
