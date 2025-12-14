//
//  ChatRoomUser.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Vapor
import Fluent

final class ChatRoomUser: Model, @unchecked Sendable {
    static let schema = "chat_room_users"
    
    @ID(key: .id)
    var id: UUID?
    
    @Parent(key: "chat_room_id")
    var chatRoom: ChatRoom
    
    @Parent(key: "user_id")
    var user: User
    
    @Timestamp(key: "joined_at", on: .create)
    var joinedAt: Date?
    
    init() { }
    
    init(id: UUID? = nil, chatRoomID: UUID, userID: UUID) {
        self.id = id
        self.$chatRoom.id = chatRoomID
        self.$user.id = userID
    }
}






