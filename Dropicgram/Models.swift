import Foundation

struct User: Codable, Identifiable {
    let id: Int
    let username: String
    let display_name: String
    let bio: String?
    let avatar: String?
    let is_verified: Int?
    let is_private: Int?

    var isVerified: Bool { is_verified == 1 }
}

struct AuthResponse: Codable {
    let user: User
    let token: String?
}

struct Comment: Codable, Identifiable {
    let id: Int
    let body: String
    let created_at: String
    let username: String
    let display_name: String
    let avatar: String?
    let is_verified: Int?
}

struct Post: Codable, Identifiable {
    let id: Int
    let user_id: Int
    let body: String
    let image: String?
    let created_at: String
    let username: String
    let display_name: String
    let avatar: String?
    let is_verified: Int?
    let likes_count: Int
    let comments_count: Int
    let liked_by_me: Bool?
    let bookmarked: Bool?
    let pinned: Int?
    let comments: [Comment]?

    var isVerified: Bool { is_verified == 1 }
}

struct FeedResponse: Codable {
    let posts: [Post]
}

struct UserPostsResponse: Codable {
    let user: UserProfile
    let posts: [Post]
}

struct UserProfile: Codable {
    let id: Int
    let username: String
    let display_name: String
    let bio: String?
    let avatar: String?
    let cover: String?
    let is_verified: Int?
    let posts_count: Int
    let followers_count: Int
    let following_count: Int
    let is_following: Bool?
    let requested: Bool?

    var isVerified: Bool { is_verified == 1 }
}

struct NotificationItem: Codable, Identifiable {
    let id: Int
    let type: String
    let label: String
    let read: Bool
    let created_at: String
    let actor: Actor
    let post_id: Int?
}

struct Actor: Codable {
    let username: String
    let display_name: String
    let avatar: String?
}

struct NotificationsResponse: Codable {
    let notifications: [NotificationItem]
}

struct Story: Codable, Identifiable {
    let id: Int
    let user_id: Int
    let image: String
    let created_at: String
    let username: String
    let display_name: String
    let avatar: String?
}

struct StoriesResponse: Codable {
    let stories: [Story]
}

struct Conversation: Codable, Identifiable {
    var id: String { other.username }
    let other: Actor
    let last_message: String
    let last_at: String
    let unread: Int?
}

struct ConversationsResponse: Codable {
    let conversations: [Conversation]
}

struct Message: Codable, Identifiable {
    let id: Int
    let sender: String
    let body: String?
    let image: String?
    let read: Bool?
    let created_at: String
}

struct MessagesResponse: Codable {
    let messages: [Message]
}
