import SwiftUI

struct ProfileScreen: View {
    let username: String
    var isSelf: Bool = false
    @State private var profile: UserProfile?
    @State private var posts: [Post] = []

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let p = profile {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 14) {
                                LGAvatar(avatarURL: p.avatar, name: p.display_name, size: 68)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 3) {
                                        Text(p.display_name)
                                            .font(.system(size: 19, weight: .bold))
                                            .foregroundStyle(LG.textPrimary)
                                        if p.isVerified {
                                            Image(systemName: "checkmark.seal.fill")
                                                .font(.system(size: 14))
                                                .foregroundStyle(LG.accent)
                                        }
                                    }
                                    Text("@\(p.username)")
                                        .font(.system(size: 13))
                                        .foregroundStyle(LG.textSecondary)
                                }
                                Spacer()
                            }
                            HStack(spacing: 22) {
                                stat(p.posts_count, "posts")
                                stat(p.followers_count, "followers")
                                stat(p.following_count, "following")
                            }
                            if let bio = p.bio, !bio.isEmpty {
                                Text(bio).font(.system(size: 13)).foregroundStyle(LG.textSecondary)
                            }
                            if !isSelf {
                                HStack(spacing: 8) {
                                    GlassButton(
                                        title: p.is_following == true ? "Following ✓" : (p.requested == true ? "Requested ✓" : "Follow"),
                                        prominent: p.is_following != true
                                    ) {
                                        toggleFollow(p)
                                    }
                                }
                            }
                        }
                    }
                }
                ForEach(posts) { post in
                    PostCardView(post: post) { _ in }
                }
            }
            .padding()
        }
        .background(LG.background.ignoresSafeArea())
        .navigationTitle("@\(username)")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(spacing: 1) {
            Text("\(n)").font(.system(size: 15, weight: .bold)).foregroundStyle(LG.textPrimary)
            Text(label).font(.system(size: 11)).foregroundStyle(LG.textSecondary)
        }
    }

    private func toggleFollow(_ p: UserProfile) {
        let act = p.is_following == true ? "unfollow" : "follow"
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.request("/api/users/\(p.username)/\(act)", method: "POST", body: nil)
                await load()
            } catch {}
        }
    }

    private func load() async {
        do {
            let resp: UserPostsResponse = try await API.request("/api/posts/user/\(username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? username)")
            await MainActor.run {
                profile = resp.user
                posts = resp.posts
            }
        } catch {}
    }
}
