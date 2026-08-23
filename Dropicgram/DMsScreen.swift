import SwiftUI

struct DMsScreen: View {
    @State private var conversations: [Conversation] = []

    var body: some View {
        NavigationStack {
            List(conversations) { c in
                NavigationLink {
                    ThreadScreen(username: c.other.username)
                } label: {
                    HStack(spacing: 12) {
                        LGAvatar(avatarURL: c.other.avatar, name: c.other.display_name, size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.other.display_name)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(LG.textPrimary)
                            Text(c.last_message)
                                .font(.system(size: 13))
                                .foregroundStyle(LG.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if let unread = c.unread, unread > 0 {
                            Text("\(unread)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(LG.accent))
                        }
                    }
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Messages")
            .task { await load() }
        }
    }

    private func load() async {
        do {
            let resp: ConversationsResponse = try await API.request("/api/messages/conversations")
            await MainActor.run { conversations = resp.conversations }
        } catch {}
    }
}

struct ThreadScreen: View {
    let username: String
    @State private var messages: [Message] = []
    @State private var draft = ""

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(messages) { m in
                            HStack {
                                if m.sender == "me" { Spacer(minLength: 60) }
                                GlassCard(cornerRadius: 16) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        if let b = m.body, !b.isEmpty {
                                            Text(b).font(.system(size: 15)).foregroundStyle(LG.textPrimary)
                                        }
                                        HStack {
                                            Spacer()
                                            Text(timeAgo(m.created_at))
                                                .font(.system(size: 10))
                                                .foregroundStyle(LG.textSecondary)
                                        }
                                    }
                                }
                                if m.sender != "me" { Spacer(minLength: 60) }
                            }
                            .id(m.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }

            HStack(spacing: 8) {
                TextField("Message…", text: $draft)
                    .font(.system(size: 15))
                    .foregroundStyle(LG.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 999, style: .continuous).fill(.ultraThinMaterial))
                GlassButton(title: "Send", prominent: true) { send() }
            }
            .padding()
            .background(.ultraThinMaterial)
        }
        .background(LG.background.ignoresSafeArea())
        .navigationTitle("@\(username)")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            let resp: MessagesResponse = try await API.request("/api/messages/\(username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? username)")
            await MainActor.run { messages = resp.messages }
        } catch {}
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        draft = ""
        Task {
            do {
                let body = try JSONSerialization.data(withJSONObject: ["body": text])
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.request("/api/messages/\(username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? username)", method: "POST", body: body)
                await load()
            } catch {}
        }
    }
}
