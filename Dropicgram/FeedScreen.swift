import SwiftUI
import PhotosUI

struct FeedScreen: View {
    var onOpenProfile: (String) -> Void
    @State private var posts: [Post] = []
    @State private var draft = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var showPoll = false
    @State private var pollQuestion = ""
    @State private var pollOp1 = ""
    @State private var pollOp2 = ""
    @State private var posting = false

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
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(LG.textSecondary)
                        Text("Follow people or post your first pic!")
                            .font(.system(size: 13)).foregroundStyle(LG.textSecondary)
                    }
                    .padding(.top, 60)
                }
            }
            .padding()
        }
        .background(LG.background.ignoresSafeArea())
        .task { await load() }
        .refreshable { await load() }
        .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task { await postWithImage(newValue) }
        }
    }

    @State private var showPicker = false

    private var compose: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Dropicgram")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(LG.gradient)
                TextField("Share something…", text: $draft, axis: .vertical)
                    .lineLimit(2...5)
                    .font(.system(size: 15))
                    .foregroundStyle(LG.textPrimary)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.ultraThinMaterial))
                HStack {
                    Text("\(draft.count)/280")
                        .font(.system(size: 11))
                        .foregroundStyle(draft.count >= 280 ? .red : LG.textSecondary)
                    Spacer()
                }
                if showPoll {
                    TextField("Poll question", text: $pollQuestion)
                        .font(.system(size: 14)).foregroundStyle(LG.textPrimary)
                        .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(.ultraThinMaterial))
                    TextField("Option 1", text: $pollOp1)
                        .font(.system(size: 14)).foregroundStyle(LG.textPrimary)
                        .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(.ultraThinMaterial))
                    TextField("Option 2", text: $pollOp2)
                        .font(.system(size: 14)).foregroundStyle(LG.textPrimary)
                        .padding(10).background(RoundedRectangle(cornerRadius: 10).fill(.ultraThinMaterial))
                }
                HStack(spacing: 8) {
                    GlassButton(title: "📷", prominent: false) { showPicker = true }
                    GlassButton(title: "📊 Poll", prominent: false) { showPoll.toggle() }
                    GlassButton(title: "💾 Draft", prominent: false) { saveDraft() }
                    Spacer()
                    GlassButton(title: posting ? "…" : "Post", prominent: true) { postText() }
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

    private func postText() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty || showPoll else { return }
        posting = true
        Task {
            do {
                var dict: [String: Any] = [:]
                if !text.isEmpty { dict["body"] = text }
                if showPoll {
                    let opts = [pollOp1, pollOp2].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                    if opts.count >= 2 {
                        dict["poll_question"] = try JSONSerialization.data(withJSONObject: ["question": pollQuestion, "options": opts])
                    }
                }
                struct CreateResp: Codable { struct PD: Codable { let id: Int }; let post: PD }
                let body = try JSONSerialization.data(withJSONObject: ["body": text])
                let _: CreateResp = try await API.request("/api/posts", method: "POST", body: body)
                await MainActor.run {
                    draft = ""; pollQuestion = ""; pollOp1 = ""; pollOp2 = ""; showPoll = false; posting = false
                }
                await load()
            } catch { await MainActor.run { posting = false } }
        }
    }

    private func postWithImage(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let filename = "photo-\(UUID().uuidString.prefix(8)).jpg"
        let text = draft.trimmingCharacters(in: .whitespaces)
        let form: [String: String] = text.isEmpty ? [:] : ["body": text]
        posting = true
        Task {
            do {
                struct CreateResp: Codable { let ok: Bool? }
                let _: CreateResp = try await API.upload("/api/posts", form: form, image: (data, filename, "image/jpeg"))
                await MainActor.run { draft = ""; posting = false }
                await load()
            } catch { await MainActor.run { posting = false } }
        }
    }

    private func saveDraft() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let body = try JSONSerialization.data(withJSONObject: ["body": text])
                let _: Resp = try await API.request("/api/misc/drafts", method: "POST", body: body)
            } catch {}
        }
    }
}
