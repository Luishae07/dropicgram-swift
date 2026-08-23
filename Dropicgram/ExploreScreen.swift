import SwiftUI

struct ExploreScreen: View {
    @State private var posts: [Post] = []
    @State private var trends: [String] = []
    @State private var searchText = ""
    @State private var users: [Actor] = []
    @State private var searched = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Search bar
                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(LG.textSecondary)
                            TextField("Search people…", text: $searchText)
                                .font(.system(size: 15))
                                .foregroundStyle(LG.textPrimary)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .onSubmit { runSearch() }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 999, style: .continuous).fill(.ultraThinMaterial))

                        GlassButton(title: "Go", prominent: true) { runSearch() }
                    }

                    if searched {
                        userResults
                    } else {
                        // Trending
                        if !trends.isEmpty {
                            GlassCard {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Trending")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(LG.textPrimary)
                                    ForEach(trends, id: \.self) { tag in
                                        HStack {
                                            Text("#\(tag)")
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(LG.accent)
                                            Spacer()
                                        }
                                    }
                                }
                            }
                        }
                        // Explore feed
                        ForEach(posts) { post in
                            PostCardView(post: post) { _ in }
                        }
                        if posts.isEmpty {
                            Text("No posts yet — be the first!")
                                .font(.system(size: 14))
                                .foregroundStyle(LG.textSecondary)
                                .padding(.top, 40)
                        }
                    }
                }
                .padding()
            }
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Explore")
            .task { await load() }
        }
    }

    private var userResults: some View {
        VStack(spacing: 10) {
            if users.isEmpty {
                Text("No users found")
                    .font(.system(size: 14))
                    .foregroundStyle(LG.textSecondary)
                    .padding(.top, 30)
            }
            ForEach(users, id: \.username) { u in
                GlassCard {
                    HStack(spacing: 12) {
                        LGAvatar(avatarURL: u.avatar, name: u.display_name, size: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(u.display_name)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(LG.textPrimary)
                            Text("@\(u.username)")
                                .font(.system(size: 13))
                                .foregroundStyle(LG.textSecondary)
                        }
                        Spacer()
                    }
                }
            }
        }
    }

    private func load() async {
        async let postsReq: FeedResponse = API.request("/api/posts/explore")
        async let trendsReq: TrendsResponse = API.request("/api/search/trending")
        do {
            let (postsResp, trendsResp) = try await (postsReq, trendsReq)
            await MainActor.run {
                posts = postsResp.posts
                trends = trendsResp.trends.map { $0.tag }
            }
        } catch {}
    }

    private func runSearch() {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        searched = true
        Task {
            do {
                struct SearchResp: Codable { let users: [Actor] }
                let r: SearchResp = try await API.request("/api/search?q=\(q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q)")
                await MainActor.run { users = r.users }
            } catch {}
        }
    }
}

struct TrendsResponse: Codable {
    struct Trend: Codable { let tag: String }
    let trends: [Trend]
}
