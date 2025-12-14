//
//  ChatRoom.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Vapor
import Fluent

final class ChatRoom: Model, Content, @unchecked Sendable {
    static let schema = "chat_rooms"
    
    @ID(key: .id)
    var id: UUID?
    
    @OptionalField(key: "name")
    var name: String?
    
    @Field(key: "is_group")
    var isGroup: Bool
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    // Relationships
    @Siblings(through: ChatRoomUser.self, from: \.$chatRoom, to: \.$user)
    var users: [User]
    
    @Children(for: \.$chatRoom)
    var messages: [Message]
    
    init() { }
    
    init(id: UUID? = nil, name: String? = nil, isGroup: Bool) {
        self.id = id
        self.name = name
        self.isGroup = isGroup
    }
}

struct ChatRoomDTO: Content, Sendable {
    let id: UUID
    let name: String?
    let isGroup: Bool
    let participants: [UserPublicDTO]
    let lastMessage: MessageDTO?
    let unreadCount: Int?
    
    init(from chatRoom: ChatRoom, participants: [User], lastMessage: Message? = nil, unreadCount: Int? = nil) {
        self.id = chatRoom.id!
        self.name = chatRoom.name
        self.isGroup = chatRoom.isGroup
        self.participants = participants.map { UserPublicDTO(from: $0) }
        self.lastMessage = lastMessage.map { MessageDTO(from: $0) }
        self.unreadCount = unreadCount
    }
}

struct CreateChatRoomRequest: Content {
    let participantId: UUID  // For 1-on-1 chat
}
