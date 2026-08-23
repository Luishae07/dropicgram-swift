import SwiftUI
import PhotosUI

struct StoriesScreen: View {
    @State private var stories: [Story] = []
    @State private var showPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var viewing: Story?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    GlassButton(title: "Add story", systemImage: "plus") {
                        showPicker = true
                    }
                    ForEach(stories) { s in
                        Button { viewing = s } label: {
                            GlassCard {
                                HStack(spacing: 12) {
                                    LGAvatar(avatarURL: s.avatar, name: s.display_name, size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.display_name)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(LG.textPrimary)
                                        Text(timeAgo(s.created_at))
                                            .font(.system(size: 12))
                                            .foregroundStyle(LG.textSecondary)
                                    }
                                    Spacer()
                                    if let url = API.assetURL(s.image) {
                                        AsyncImage(url: url) { phase in
                                            if let img = phase.image {
                                                img.resizable().scaledToFill()
                                            } else {
                                                Color.black
                                            }
                                        }
                                        .frame(width: 56, height: 56)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if stories.isEmpty {
                        Text("No stories yet. Post one!")
                            .font(.system(size: 14))
                            .foregroundStyle(LG.textSecondary)
                            .padding(.top, 60)
                    }
                }
                .padding()
            }
            .background(LG.background.ignoresSafeArea())
            .navigationTitle("Stories")
            .task { await load() }
            .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, newValue in
                guard let newValue else { return }
                Task { await uploadStory(newValue) }
            }
            .fullScreenCover(item: $viewing) { story in
                StoryViewer(story: story)
            }
        }
    }

    private func load() async {
        do {
            let resp: StoriesResponse = try await API.request("/api/stories")
            await MainActor.run { stories = resp.stories }
        } catch {}
    }

    private func uploadStory(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            struct Resp: Codable { let ok: Bool? }
            let _: Resp = try await API.upload("/api/stories", form: [:], image: (data, "story.jpg", "image/jpeg"))
            await load()
        } catch {}
    }
}

struct StoryViewer: View {
    let story: Story
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let url = API.assetURL(story.image) {
                AsyncImage(url: url) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFit()
                    } else {
                        ProgressView().tint(.white)
                    }
                }
            }
            VStack {
                HStack {
                    LGAvatar(avatarURL: story.avatar, name: story.display_name, size: 36)
                    Text(story.display_name).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                    }
                }
                .padding()
                Spacer()
            }
        }
        .onAppear { markViewed() }
    }

    private func markViewed() {
        Task {
            do {
                struct Resp: Codable { let ok: Bool? }
                let _: Resp = try await API.request("/api/stories/\(story.id)/view", method: "POST", body: nil)
            } catch {}
        }
    }
}
