//
//  Message.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Vapor
import Fluent

final class Message: Model, Content, @unchecked Sendable {
    static let schema = "messages"
    
    @ID(key: .id)
    var id: UUID?
    
    @Field(key: "content")
    var content: String
    
    @Parent(key: "sender_id")
    var sender: User
    
    @Parent(key: "chat_room_id")
    var chatRoom: ChatRoom
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    init() { }
    
    init(id: UUID? = nil, content: String, senderID: UUID, chatRoomID: UUID) {
        self.id = id
        self.content = content
        self.$sender.id = senderID
        self.$chatRoom.id = chatRoomID
    }
}

// MARK: - DTOs
struct MessageDTO: Content, Sendable {
    let id: UUID
    let content: String
    let senderId: UUID
    let senderName: String
    let chatRoomId: UUID
    let timestamp: Date
    
    init(from message: Message, senderName: String? = nil) {
        self.id = message.id!
        self.content = message.content
        self.senderId = message.$sender.id
        self.senderName = senderName ?? "Unknown"
        self.chatRoomId = message.$chatRoom.id
        self.timestamp = message.createdAt ?? Date()
    }
}

struct SendMessageRequest: Content {
    let chatRoomId: UUID
    let content: String
}
