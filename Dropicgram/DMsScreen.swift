import SwiftUI

struct DMsScreen: View {
    @State private var conversations: [Conversation] = []

    var body: some View {
        NavigationStack {
            List(conversations) { c in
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
