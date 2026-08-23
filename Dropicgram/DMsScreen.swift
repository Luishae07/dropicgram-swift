import SwiftUI
import PhotosUI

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
    @State private var showPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var otherTyping = false

    var body: some View {
        VStack(spacing: 0) {
            if otherTyping {
                HStack {
                    Text("typing…")
                        .font(.system(size: 12, weight: .regular))
                        .italic()
                        .foregroundStyle(LG.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(messages) { m in
                            HStack {
                                if m.sender == "me" { Spacer(minLength: 60) }
                                GlassCard(cornerRadius: 16) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        if let img = API.assetURL(m.image) {
                                            AsyncImage(url: img) { phase in
                                                if let img = phase.image {
                                                    img.resizable().scaledToFit()
                                                } else {
                                                    Color.black
                                                }
                                            }
                                            .frame(maxWidth: 180)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                        }
                                        if let b = m.body, !b.isEmpty {
                                            Text(b).font(.system(size: 15)).foregroundStyle(LG.textPrimary)
                                        }
                                        HStack {
                                            Spacer()
                                            Text(timeAgo(m.created_at))
                                                .font(.system(size: 10))
                                                .foregroundStyle(LG.textSecondary)
                                            if m.sender == "me" {
                                                Image(systemName: (m.read ?? false) ? "checkmark.circle.fill" : "checkmark.circle")
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(LG.textSecondary)
                                            }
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
                GlassButton(title: "📷", prominent: false) { showPicker = true }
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
        .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            if let item { Task { await sendPhoto(item) } }
        }
        .onAppear { WSClient.shared.onEvent = handleWS }
    }

    private func handleWS(_ event: WSClient.WSEvent) {
        switch event {
        case .typing:
            otherTyping = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { otherTyping = false }
        case .dm:
            Task { await load() }
        case .notification:
            break
        }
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
                WSClient.shared.send(["type": "typing", "to": username])
                await load()
            } catch {}
        }
    }

    private func sendPhoto(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.upload("/api/messages/\(username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? username)", form: [:], image: (data, "dm.jpg", "image/jpeg"))
                await load()
            } catch {}
        }
    }
}
