//
//  User.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Vapor
import Fluent

final class User: Model, Content, @unchecked Sendable {
    static let schema = "users"
    
    @ID(key: .id)
    var id: UUID?
    
    @Field(key: "name")
    var name: String
    
    @Field(key: "email")
    var email: String
    
    @Field(key: "password_hash")
    var passwordHash: String
    
    @OptionalField(key: "avatar_url")
    var avatarURL: String?
    
    @Field(key: "is_online")
    var isOnline: Bool
    
    @OptionalField(key: "last_seen")
    var lastSeen: Date?
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    // Relationships
    @Siblings(through: ChatRoomUser.self, from: \.$user, to: \.$chatRoom)
    var chatRooms: [ChatRoom]
    
    @Children(for: \.$sender)
    var messages: [Message]
    
    init() { }
    
    init(id: UUID? = nil, name: String, email: String, passwordHash: String, avatarURL: String? = nil) {
        self.id = id
        self.name = name
        self.email = email
        self.passwordHash = passwordHash
        self.avatarURL = avatarURL
        self.isOnline = false
    }
}

// MARK: - DTOs
struct UserDTO: Content, Sendable {
    let id: UUID
    let name: String
    let email: String
    let avatarURL: String?
    let isOnline: Bool
    let lastSeen: Date?
    
    init(from user: User) {
        self.id = user.id!
        self.name = user.name
        self.email = user.email
        self.avatarURL = user.avatarURL
        self.isOnline = user.isOnline
        self.lastSeen = user.lastSeen
    }
}

struct UserPublicDTO: Content, Sendable {
    let id: UUID
    let name: String
    let avatarURL: String?
    let isOnline: Bool
    
    init(from user: User) {
        self.id = user.id!
        self.name = user.name
        self.avatarURL = user.avatarURL
        self.isOnline = user.isOnline
    }
}

struct RegisterRequest: Content {
    let name: String
    let email: String
    let password: String
}

struct LoginRequest: Content {
    let email: String
    let password: String
}

struct LoginResponse: Content {
    let user: UserDTO
    let token: String
}
