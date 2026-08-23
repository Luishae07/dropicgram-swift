import SwiftUI

struct PostCardView: View {
    let post: Post
    var onTapUser: (String) -> Void = { _ in }
    @State private var liked: Bool
    @State private var likes: Int
    @State private var showComments = false
    @State private var comment = ""
    @State private var comments: [Comment]
    @State private var saved: Bool
    @State private var showReactions = false
    @State private var showMenu = false
    @State private var quotedBody = ""

    init(post: Post, onTapUser: @escaping (String) -> Void = { _ in }) {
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
                if isRepost {
                    repostLabel
                }
                quotedBlock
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
                        .padding(.bottom, 8)
                }
                if let poll = post.poll {
                    pollView(poll)
                }
                if let reactions = post.reactions, !reactions.isEmpty {
                    Text(reactions.map { $0.emoji }.joined(separator: " "))
                        .font(.system(size: 16))
                        .padding(.bottom, 6)
                }
                actions
                if showComments {
                    commentsSection
                }
            }
        }
        .contextMenu {
            Button { react("❤️") } label: { Label("React ❤️", systemImage: "heart") }
            Button { react("😂") } label: { Label("React 😂", systemImage: "face.smiling") }
            Button { react("🔥") } label: { Label("React 🔥", systemImage: "flame") }
            Divider()
            Button { repost() } label: { Label("Repost", systemImage: "arrow.2.squarepath") }
            Button { showQuoteSheet = true } label: { Label("Quote post", systemImage: "quote.bubble") }
            Button { toggleSave() } label: { Label(saved ? "Unsave" : "Save", systemImage: "bookmark") }
            Divider()
            if post.is_owner == true {
                Button { pin() } label: { Label(post.isPinned ? "Unpin" : "Pin", systemImage: "pin") }
                Button { editMode = true } label: { Label("Edit", systemImage: "pencil") }
                Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
            }
            Divider()
            Button { report() } label: { Label("Report", systemImage: "flag") }
            Button { share() } label: { Label("Share", systemImage: "square.and.arrow.up") }
        }
        .sheet(isPresented: $showQuoteSheet) { quoteSheet }
        .sheet(isPresented: $editMode) { editSheet }
        .sheet(isPresented: $showReactions) { reactionPicker }
    }

    @State private var showQuoteSheet = false
    @State private var editMode = false

    private var isRepost: Bool { post.original_post_id != nil && (post.op_body?.isEmpty ?? true) }

    private var repostLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.2.squarepath").font(.system(size: 12))
            Text("reposted")
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(LG.textSecondary)
        .padding(.bottom, 6)
    }

    @ViewBuilder private var quotedBlock: some View {
        if let opName = post.op_display_name, !opName.isEmpty {
            GlassCard(cornerRadius: 12) {
                HStack(spacing: 8) {
                    LGAvatar(avatarURL: post.op_avatar, name: opName, size: 24)
                    Text(opName).font(.system(size: 13, weight: .bold)).foregroundStyle(LG.textPrimary)
                    Spacer()
                }
                if let opBody = post.op_body, !opBody.isEmpty {
                    Text(opBody).font(.system(size: 13)).foregroundStyle(LG.textPrimary).padding(.top, 4)
                }
                if let opImg = post.op_image, let url = API.assetURL(opImg) {
                    AsyncImage(url: url) { phase in
                        if let img = phase.image {
                            img.resizable().scaledToFill()
                        } else {
                            Color.black
                        }
                    }
                    .frame(height: 120).clipShape(RoundedRectangle(cornerRadius: 8)).padding(.top, 6)
                }
            }
            .padding(.bottom, 8)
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
                    Text(post.display_name).font(.system(size: 14, weight: .bold)).foregroundStyle(LG.textPrimary)
                    if post.isVerified { Image(systemName: "checkmark.seal.fill").font(.system(size: 12)).foregroundStyle(LG.accent) }
                    if post.isPinned { Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(LG.textSecondary) }
                }
                Text("@\(post.username)").font(.system(size: 12)).foregroundStyle(LG.textSecondary)
            }
            Spacer()
            Text(timeAgo(post.created_at)).font(.system(size: 11)).foregroundStyle(LG.textSecondary)
        }
    }

    private var actions: some View {
        HStack(spacing: 18) {
            Button { toggleLike() } label: {
                HStack(spacing: 4) {
                    Image(systemName: liked ? "heart.fill" : "heart").foregroundStyle(liked ? .pink : LG.textSecondary)
                    Text("\(likes)").foregroundStyle(LG.textSecondary)
                }.font(.system(size: 14, weight: .semibold))
            }.buttonStyle(.plain)

            Button { withAnimation { showComments.toggle() } } label: {
                HStack(spacing: 4) {
                    Image(systemName: "bubble.left")
                    Text("\(post.comments_count)")
                }.font(.system(size: 14, weight: .semibold)).foregroundStyle(LG.textSecondary)
            }.buttonStyle(.plain)

            Button { showReactions = true } label: {
                Image(systemName: "face.smiling").font(.system(size: 15)).foregroundStyle(LG.textSecondary)
            }.buttonStyle(.plain)

            Button { repost() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.2.squarepath")
                    Text("\(post.reposts_count ?? 0)")
                }.font(.system(size: 14, weight: .semibold)).foregroundStyle(LG.textSecondary)
            }.buttonStyle(.plain)

            Spacer()

            Button { toggleSave() } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(saved ? LG.accent : LG.textSecondary).font(.system(size: 15))
            }.buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private func pollView(_ poll: Poll) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(poll.question).font(.system(size: 14, weight: .bold)).foregroundStyle(LG.textPrimary)
            if let voted = poll.voted_option {
                ForEach(poll.options) { opt in
                    let total = poll.total_votes ?? 1
                    let pct = total > 0 ? Int(Double(opt.votes) / Double(total) * 100) : 0
                    HStack {
                        Text(opt.text).font(.system(size: 13)).foregroundStyle(LG.textPrimary)
                        Spacer()
                        Text("\(pct)%").font(.system(size: 12)).foregroundStyle(opt.id == voted ? LG.accent : LG.textSecondary)
                    }
                    .padding(8)
                    .background(
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 8).fill(.ultraThinMaterial)
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(opt.id == voted ? LG.accent : LG.accent.opacity(0.2))
                                    .frame(width: geo.size.width * CGFloat(pct) / 100)
                            }
                        }
                    )
                }
            } else {
                ForEach(poll.options) { opt in
                    Button { vote(pollId: poll.id, optionId: opt.id) } label: {
                        HStack {
                            Text(opt.text).font(.system(size: 13)).foregroundStyle(LG.textPrimary)
                            Spacer()
                        }
                        .padding(9)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.ultraThinMaterial))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(.white.opacity(0.1))
            ForEach(comments) { c in
                HStack(alignment: .top, spacing: 8) {
                    LGAvatar(avatarURL: c.avatar, name: c.display_name, size: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(c.display_name) · \(timeAgo(c.created_at))")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(LG.textSecondary)
                        Text(c.body).font(.system(size: 13)).foregroundStyle(LG.textPrimary)
                    }
                }
            }
            HStack(spacing: 8) {
                TextField("Add a comment…", text: $comment)
                    .font(.system(size: 13)).foregroundStyle(LG.textPrimary)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(Capsule().fill(.ultraThinMaterial))
                GlassButton(title: "Post") { sendComment() }
            }
        }
        .padding(.top, 8)
    }

    private var reactionPicker: some View {
        VStack(spacing: 16) {
            Text("React").font(.system(size: 16, weight: .bold)).foregroundStyle(LG.textPrimary)
            HStack(spacing: 18) {
                ForEach(["❤️", "😂", "👍", "🔥", "😮", "😢"], id: \.self) { e in
                    Button { react(e) } label: {
                        Text(e).font(.system(size: 32))
                    }
                }
            }
            Button { showReactions = false } label: {
                Text("Close").font(.system(size: 14)).foregroundStyle(LG.textSecondary)
            }
        }
        .padding(30)
        .presentationDetents([.height(180)])
        .presentationBackground(.ultraThinMaterial)
    }

    private var quoteSheet: some View {
        NavigationStack {
            VStack {
                TextField("Add your take…", text: $quotedBody, axis: .vertical)
                    .lineLimit(3...6).font(.system(size: 15)).foregroundStyle(LG.textPrimary)
                    .padding(12).background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                GlassButton(title: "Quote", prominent: true) { quote() }
                Spacer()
            }
            .padding()
            .navigationTitle("Quote post")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { showQuoteSheet = false } } }
        }
    }

    private var editSheet: some View {
        NavigationStack {
            VStack {
                TextField("Edit post…", text: $quotedBody, axis: .vertical)
                    .lineLimit(3...6).font(.system(size: 15)).foregroundStyle(LG.textPrimary)
                    .padding(12).background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                GlassButton(title: "Save", prominent: true) { editPost() }
                Spacer()
            }
            .padding()
            .navigationTitle("Edit post")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { editMode = false } } }
        }
        .onAppear { quotedBody = post.body }
    }

    private func toggleLike() {
        let act = liked ? "unlike" : "like"
        liked.toggle(); likes += liked ? 1 : -1
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let r: Resp = try await API.request("/api/posts/\(post.id)/\(act)", method: "POST", body: nil)
                await MainActor.run { liked = r.post.liked_by_me ?? liked; likes = r.post.likes_count }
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
            } catch { await MainActor.run { saved.toggle() } }
        }
    }

    private func react(_ emoji: String) {
        showReactions = false
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let body = try JSONSerialization.data(withJSONObject: ["emoji": emoji])
                let _: Resp = try await API.request("/api/posts/\(post.id)/react", method: "POST", body: body)
            } catch {}
        }
    }

    private func repost() {
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let _: Resp = try await API.request("/api/posts/\(post.id)/repost", method: "POST", body: nil)
            } catch {}
        }
    }

    private func quote() {
        let text = quotedBody.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        showQuoteSheet = false
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let body = try JSONSerialization.data(withJSONObject: ["body": text])
                let _: Resp = try await API.request("/api/posts/\(post.id)/quote", method: "POST", body: body)
            } catch {}
        }
    }

    private func pin() {
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let _: Resp = try await API.request("/api/posts/\(post.id)/pin", method: "POST", body: nil)
            } catch {}
        }
    }

    private func editPost() {
        let text = quotedBody.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        editMode = false
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let body = try JSONSerialization.data(withJSONObject: ["body": text])
                let _: Resp = try await API.request("/api/posts/\(post.id)", method: "PUT", body: body)
            } catch {}
        }
    }

    private func delete() {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.request("/api/posts/\(post.id)", method: "DELETE", body: nil)
            } catch {}
        }
    }

    private func report() {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let body = try JSONSerialization.data(withJSONObject: ["target_type": "post", "target_id": post.id, "reason": "reported from iOS"])
                let _: Resp = try await API.request("/api/misc/reports", method: "POST", body: body)
            } catch {}
        }
    }

    private func vote(pollId: Int, optionId: Int) {
        Task {
            do {
                struct Resp: Codable { let post: Post }
                let body = try JSONSerialization.data(withJSONObject: ["option_id": optionId])
                let _: Resp = try await API.request("/api/posts/polls/\(pollId)/vote", method: "POST", body: body)
            } catch {}
        }
    }

    private func share() {
        let text = "\(post.display_name) on Dropicgram: \(post.body)"
        let items: [Any] = [text]
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first?.rootViewController else { return }
        let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
        root.present(av, animated: true)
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
                await MainActor.run { comments = r.post.comments ?? [] }
            } catch {}
        }
    }
}
