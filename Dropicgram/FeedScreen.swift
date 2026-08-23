import SwiftUI

struct FeedScreen: View {
    var onOpenProfile: (String) -> Void
    @State private var posts: [Post] = []
    @State private var draft = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                compose
                ForEach(posts) { post in
                    PostCardView(post: post, onTapUser: onOpenProfile)
                }
                if posts.isEmpty {
                    VStack(spacing: 8) {
                        Text("Nothing here yet")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(LG.textSecondary)
                        Text("Follow people or post your first pic!")
                            .font(.system(size: 13))
                            .foregroundStyle(LG.textSecondary)
                    }
                    .padding(.top, 60)
                }
            }
            .padding()
        }
        .background(LG.background.ignoresSafeArea())
        .task { await load() }
        .refreshable { await load() }
    }

    private var compose: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Dropicgram")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(LG.gradient)
                TextField("Share something…", text: $draft, axis: .vertical)
                    .lineLimit(2...4)
                    .font(.system(size: 15))
                    .foregroundStyle(LG.textPrimary)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.ultraThinMaterial))
                HStack {
                    GlassButton(title: "Post") { createPost() }
                        .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func load() async {
        do {
            let resp: FeedResponse = try await API.request("/api/posts/feed")
            await MainActor.run { posts = resp.posts }
        } catch {}
    }

    private func createPost() {
        let text = draft
        draft = ""
        Task {
            do {
                struct CreateResp: Codable {
                    struct PostData: Codable { let id: Int }
                    let post: PostData
                }
                let body = try JSONSerialization.data(withJSONObject: ["body": text])
                let _: CreateResp = try await API.request("/api/posts", method: "POST", body: body)
                await load()
            } catch {}
        }
    }
}
