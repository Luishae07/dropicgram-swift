import SwiftUI
import PhotosUI

struct SettingsScreen: View {
    let user: User
    var onLogout: () -> Void
    @State private var settings: SettingsModel = SettingsModel(dark_mode: 1, notif_likes: 1, notif_comments: 1, notif_follows: 1, notif_mentions: 1, notif_messages: 1)
    @State private var showProfile = false
    @State private var showPassword = false
    @State private var showDrafts = false
    @State private var showRequests = false
    @State private var showSaved = false
    @State private var showMutedWords = false
    @State private var showStats = false
    @State private var stats: StatsResponse?

    var body: some View {
        NavigationStack {
            List {
                Section("Account") {
                    Button { showProfile = true } label: { Label("Edit profile", systemImage: "pencil").foregroundStyle(LG.textPrimary) }
                    Button { showPassword = true } label: { Label("Change password", systemImage: "lock").foregroundStyle(LG.textPrimary) }
                    Button { showRequests = true } label: { Label("Follow requests", systemImage: "person.2").foregroundStyle(LG.textPrimary) }
                    Toggle("Private account", isOn: Binding(
                        get: { user.is_private == 1 },
                        set: { newVal in togglePrivacy(newVal) }
                    ))
                }
                .listRowBackground(Color.clear)

                Section("Notifications") {
                    Toggle("Likes", isOn: toggleBinding("notif_likes"))
                    Toggle("Comments & replies", isOn: toggleBinding("notif_comments"))
                    Toggle("Follows", isOn: toggleBinding("notif_follows"))
                    Toggle("Mentions", isOn: toggleBinding("notif_mentions"))
                    Toggle("Messages", isOn: toggleBinding("notif_messages"))
                }
                .listRowBackground(Color.clear)

                Section("Content") {
                    Button { showDrafts = true } label: { Label("Drafts", systemImage: "doc.text").foregroundStyle(LG.textPrimary) }
                    Button { showSaved = true } label: { Label("Saved posts", systemImage: "bookmark").foregroundStyle(LG.textPrimary) }
                    Button { showMutedWords = true } label: { Label("Muted words", systemImage: "hand.raised").foregroundStyle(LG.textPrimary) }
                }
                .listRowBackground(Color.clear)

                Section("Data") {
                    Button { exportData() } label: { Label("Export my data", systemImage: "square.and.arrow.down").foregroundStyle(LG.textPrimary) }
                    Button { loadStats() } label: { Label("My stats", systemImage: "chart.bar").foregroundStyle(LG.textPrimary) }
                    if let stats {
                        ForEach([(stats.posts, "Posts"), (stats.likes_received, "Likes"), (stats.followers, "Followers")], id: \.1) { n, l in
                            HStack {
                                Text(l).foregroundStyle(LG.textSecondary)
                                Spacer()
                                Text("\(n)").foregroundStyle(LG.textPrimary)
                            }
                        }
                    }
                }
                .listRowBackground(Color.clear)

                Section {
                    Button(role: .destructive) { confirmDelete() } label: {
                        Label("Delete account", systemImage: "trash").foregroundStyle(.red)
                    }
                    Button { onLogout() } label: {
                        Label("Log out", systemImage: "rectangle.portrait.and.arrow.right").foregroundStyle(.red)
                    }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .task { await loadSettings() }
            .sheet(isPresented: $showProfile) { EditProfileScreen(user: user) }
            .sheet(isPresented: $showPassword) { PasswordScreen() }
            .sheet(isPresented: $showDrafts) { DraftsScreen() }
            .sheet(isPresented: $showRequests) { RequestsScreen() }
            .sheet(isPresented: $showSaved) { SavedScreen() }
            .sheet(isPresented: $showMutedWords) { MutedWordsScreen() }
        }
    }

    private func toggleBinding(_ key: String) -> Binding<Bool> {
        Binding(
            get: {
                switch key {
                case "notif_likes": return settings.notif_likes == 1
                case "notif_comments": return settings.notif_comments == 1
                case "notif_follows": return settings.notif_follows == 1
                case "notif_mentions": return settings.notif_mentions == 1
                default: return settings.notif_messages == 1
                }
            },
            set: { newVal in
                switch key {
                case "notif_likes": settings.notif_likes = newVal ? 1 : 0
                case "notif_comments": settings.notif_comments = newVal ? 1 : 0
                case "notif_follows": settings.notif_follows = newVal ? 1 : 0
                case "notif_mentions": settings.notif_mentions = newVal ? 1 : 0
                default: settings.notif_messages = newVal ? 1 : 0
                }
                saveSettings()
            }
        )
    }

    private func loadSettings() async {
        do {
            let r: SettingsResponse = try await API.request("/api/account/settings")
            await MainActor.run { settings = r.settings }
        } catch {}
    }

    private func saveSettings() {
        Task {
            do {
                struct Resp: Codable { let settings: SettingsModel }
                let body = try JSONEncoder().encode(settings)
                let _: Resp = try await API.request("/api/account/settings", method: "PUT", body: body)
            } catch {}
        }
    }

    private func togglePrivacy(_ on: Bool) {
        Task {
            do {
                struct Resp: Codable { let user: User }
                let body = try JSONSerialization.data(withJSONObject: ["is_private": on])
                let _: Resp = try await API.request("/api/account/privacy", method: "PUT", body: body)
            } catch {}
        }
    }

    private func loadStats() {
        Task {
            do {
                let r: StatsResponse = try await API.request("/api/misc/stats")
                await MainActor.run { stats = r }
            } catch {}
        }
    }

    private func exportData() {
        Task {
            do {
                let url = URL(string: APIConfig.base + "/api/misc/export")!
                var req = URLRequest(url: url)
                if let token = APIConfig.token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
                let (data, _) = try await URLSession.shared.data(for: req)
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let file = docs.appendingPathComponent("dropicgram-export.json")
                try data.write(to: file)
            } catch {}
        }
    }

    private func confirmDelete() {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.request("/api/account/account", method: "DELETE", body: nil)
                APIConfig.clearSession()
                onLogout()
            } catch {}
        }
    }
}

struct EditProfileScreen: View {
    let user: User
    @State private var displayName = ""
    @State private var bio = ""
    @State private var avatarItem: PhotosPickerItem?
    @State private var coverItem: PhotosPickerItem?
    @State private var showAvatarPicker = false
    @State private var showCoverPicker = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Avatar & cover") {
                    Button { showAvatarPicker = true } label: { Label("Change avatar", systemImage: "person.crop.circle").foregroundStyle(LG.textPrimary) }
                    Button { showCoverPicker = true } label: { Label("Change cover", systemImage: "photo").foregroundStyle(LG.textPrimary) }
                }
                Section("Profile") {
                    TextField("Display name", text: $displayName)
                    TextField("Bio", text: $bio, axis: .vertical).lineLimit(3...5)
                }
            }
            .scrollContentBackground(.hidden)
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Edit profile")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Save") { save() } }
            }
            .onAppear {
                displayName = user.display_name
                bio = user.bio ?? ""
            }
            .photosPicker(isPresented: $showAvatarPicker, selection: $avatarItem, matching: .images)
            .photosPicker(isPresented: $showCoverPicker, selection: $coverItem, matching: .images)
            .onChange(of: avatarItem) { _, item in if let item { Task { await uploadAvatar(item) } } }
            .onChange(of: coverItem) { _, item in if let item { Task { await uploadCover(item) } } }
        }
    }

    private func save() {
        Task {
            do {
                struct Resp: Codable { let user: User }
                let body = try JSONSerialization.data(withJSONObject: ["display_name": displayName, "bio": bio])
                let _: Resp = try await API.request("/api/account/profile", method: "PUT", body: body)
            } catch {}
        }
    }

    private func uploadAvatar(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        Task {
            do {
                struct Resp: Codable { let user: User }
                let _: Resp = try await API.upload("/api/account/avatar", form: [:], image: (data, "avatar.jpg", "image/jpeg"))
            } catch {}
        }
    }

    private func uploadCover(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        Task {
            do {
                struct Resp: Codable { let user: User }
                let _: Resp = try await API.upload("/api/account/cover", form: [:], image: (data, "cover.jpg", "image/jpeg"))
            } catch {}
        }
    }
}

struct PasswordScreen: View {
    @State private var current = ""
    @State private var next = ""
    @State private var done = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                SecureField("Current password", text: $current)
                SecureField("New password (min 6)", text: $next)
            }
            .scrollContentBackground(.hidden)
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Change password")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Save") { change() } }
            }
            .alert("Password changed", isPresented: $done) {
                Button("OK") { dismiss() }
            }
        }
    }

    private func change() {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let body = try JSONSerialization.data(withJSONObject: ["current": current, "next": next])
                let _: Resp = try await API.request("/api/account/password", method: "PUT", body: body)
                await MainActor.run { done = true }
            } catch {}
        }
    }
}

struct DraftsScreen: View {
    @State private var drafts: [Draft] = []

    var body: some View {
        NavigationStack {
            List(drafts) { d in
                VStack(alignment: .leading, spacing: 4) {
                    Text(d.body).font(.system(size: 14)).foregroundStyle(LG.textPrimary)
                    Text(timeAgo(d.created_at)).font(.system(size: 11)).foregroundStyle(LG.textSecondary)
                }
                .listRowBackground(Color.clear)
                .swipeActions {
                    Button(role: .destructive) { delete(d) } label: { Label("Delete", systemImage: "trash") }
                }
            }
            .scrollContentBackground(.hidden)
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Drafts")
            .task { await load() }
        }
    }

    private func load() async {
        do {
            let r: DraftsResponse = try await API.request("/api/misc/drafts")
            await MainActor.run { drafts = r.drafts }
        } catch {}
    }

    private func delete(_ d: Draft) {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.request("/api/misc/drafts/\(d.id)", method: "DELETE", body: nil)
                await load()
            } catch {}
        }
    }
}

struct RequestsScreen: View {
    @State private var users: [UserProfile] = []

    var body: some View {
        NavigationStack {
            List(users, id: \.id) { u in
                HStack {
                    LGAvatar(avatarURL: u.avatar, name: u.display_name, size: 38)
                    VStack(alignment: .leading) {
                        Text(u.display_name).font(.system(size: 14, weight: .bold)).foregroundStyle(LG.textPrimary)
                        Text("@\(u.username)").font(.system(size: 12)).foregroundStyle(LG.textSecondary)
                    }
                    Spacer()
                    Button("Accept") { respond(u, accept: true) }
                        .buttonStyle(.borderedProminent)
                    Button("Decline") { respond(u, accept: false) }
                        .buttonStyle(.bordered)
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Follow requests")
            .task { await load() }
        }
    }

    private func load() async {
        do {
            let r: UserListResponse = try await API.request("/api/search/requests")
            await MainActor.run { users = r.users }
        } catch {}
    }

    private func respond(_ u: UserProfile, accept: Bool) {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let act = accept ? "accept" : "decline"
                let _: Resp = try await API.request("/api/users/requests/\(u.username)/\(act)", method: "POST", body: nil)
                await load()
            } catch {}
        }
    }
}

struct SavedScreen: View {
    @State private var posts: [Post] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(posts) { p in PostCardView(post: p) }
                    if posts.isEmpty {
                        Text("No saved posts").font(.system(size: 14)).foregroundStyle(LG.textSecondary).padding(.top, 60)
                    }
                }
                .padding()
            }
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Saved posts")
            .task { await load() }
        }
    }

    private func load() async {
        do {
            struct Resp: Codable { let posts: [Post] }
            let r: Resp = try await API.request("/api/misc/bookmarks")
            await MainActor.run { posts = r.posts }
        } catch {}
    }
}

struct MutedWordsScreen: View {
    @State private var words: [String] = []
    @State private var newWord = ""

    var body: some View {
        NavigationStack {
            VStack {
                HStack(spacing: 8) {
                    TextField("Add a word to mute", text: $newWord)
                        .font(.system(size: 14)).foregroundStyle(LG.textPrimary)
                        .padding(12).background(RoundedRectangle(cornerRadius: 999).fill(.ultraThinMaterial))
                    GlassButton(title: "Add", prominent: true) { add() }
                }
                .padding()
                List(words, id: \.self) { w in
                    HStack {
                        Text(w).font(.system(size: 14)).foregroundStyle(LG.textPrimary)
                        Spacer()
                        Button { remove(w) } label: { Image(systemName: "xmark").foregroundStyle(LG.textSecondary) }
                    }
                    .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
            }
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Muted words")
            .task { await load() }
        }
    }

    private func load() async {
        do {
            let r: MutedWordsResponse = try await API.request("/api/misc/muted-words")
            await MainActor.run { words = r.words }
        } catch {}
    }

    private func add() {
        let w = newWord.trimmingCharacters(in: .whitespaces)
        guard !w.isEmpty else { return }
        newWord = ""
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let body = try JSONSerialization.data(withJSONObject: ["word": w])
                let _: Resp = try await API.request("/api/misc/muted-words", method: "POST", body: body)
                await load()
            } catch {}
        }
    }

    private func remove(_ w: String) {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let body = try JSONSerialization.data(withJSONObject: ["word": w])
                let _: Resp = try await API.request("/api/misc/muted-words", method: "DELETE", body: body)
                await load()
            } catch {}
        }
    }
}
