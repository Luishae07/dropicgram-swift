import SwiftUI

struct PostCardView: View {
    let post: Post
    var onTapUser: (String) -> Void
    @State private var liked: Bool
    @State private var likes: Int
    @State private var showComments = false
    @State private var comment = ""
    @State private var comments: [Comment]
    @State private var saved: Bool

    init(post: Post, onTapUser: @escaping (String) -> Void) {
        self.post = post
        self.onTapUser = onTapUser
        _liked = State(initialValue: post.liked_by_me ?? false)
        _likes = State(initialValue: post.likes_count)
        _comments = State(initialValue: post.comments ?? [])
        _saved = State(initialValue: post.bookmarked ?? false)
    }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                header
                if let img = API.assetURL(post.image) {
                    AsyncImage(url: img) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else {
                            Color.black.frame(height: 200)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.vertical, 10)
                }
                if !post.body.isEmpty {
                    Text(post.body)
                        .font(.system(size: 15))
                        .foregroundStyle(LG.textPrimary)
                        .padding(.bottom, 10)
                }
                actions
                if showComments {
                    commentsSection
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { onTapUser(post.username) } label: {
                LGAvatar(avatarURL: post.avatar, name: post.display_name, size: 38)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    Text(post.display_name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(LG.textPrimary)
                    if post.isVerified {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(LG.accent)
                    }
                }
                Text("@\(post.username)")
                    .font(.system(size: 12))
                    .foregroundStyle(LG.textSecondary)
            }
            Spacer()
            Text(timeAgo(post.created_at))
                .font(.system(size: 11))
                .foregroundStyle(LG.textSecondary)
        }
    }

    private var actions: some View {
        HStack(spacing: 16) {
            Button {
                toggleLike()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .foregroundStyle(liked ? .pink : LG.textSecondary)
                    Text("\(likes)").foregroundStyle(LG.textSecondary)
                }
                .font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(.plain)

            Button {
                withAnimation { showComments.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "bubble.left")
                    Text("\(post.comments_count)")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LG.textSecondary)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                toggleSave()
            } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(saved ? LG.accent : LG.textSecondary)
                    .font(.system(size: 15, weight: .semibold))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(.white.opacity(0.1))
            ForEach(comments) { c in
                HStack(alignment: .top, spacing: 8) {
                    LGAvatar(avatarURL: c.avatar, name: c.display_name, size: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(c.display_name) · \(timeAgo(c.created_at))")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(LG.textSecondary)
                        Text(c.body)
                            .font(.system(size: 13))
                            .foregroundStyle(LG.textPrimary)
                    }
                }
            }
            HStack(spacing: 8) {
                TextField("Add a comment…", text: $comment)
                    .font(.system(size: 13))
                    .foregroundStyle(LG.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(.ultraThinMaterial))
                GlassButton(title: "Post") { sendComment() }
            }
        }
        .padding(.top, 8)
    }

    private func toggleLike() {
        let act = liked ? "unlike" : "like"
        liked.toggle(); likes += liked ? 1 : -1
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let r: Resp = try await API.request("/api/posts/\(post.id)/\(act)", method: "POST", body: Data())
                await MainActor.run {
                    liked = r.post.liked_by_me ?? liked
                    likes = r.post.likes_count
                }
            } catch {}
        }
    }

    private func toggleSave() {
        saved.toggle()
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let method = saved ? "POST" : "DELETE"
                let _: Resp = try await API.request("/api/misc/bookmarks/\(post.id)", method: method, body: nil)
            } catch {
                await MainActor.run { saved.toggle() }
            }
        }
    }

    private func sendComment() {
        guard !comment.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let body = comment
        comment = ""
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let data = try JSONSerialization.data(withJSONObject: ["body": body])
                let r: Resp = try await API.request("/api/posts/\(post.id)/comments", method: "POST", body: data)
                await MainActor.run {
                    comments = r.post.comments ?? []
                }
            } catch {}
        }
    }
}
