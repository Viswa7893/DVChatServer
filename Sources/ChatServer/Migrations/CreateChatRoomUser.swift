//
//  CreateChatRoomUser.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Fluent

struct CreateChatRoomUser: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema("chat_room_users")
            .id()
            .field("chat_room_id", .uuid, .required, .references("chat_rooms", "id", onDelete: .cascade))
            .field("user_id", .uuid, .required, .references("users", "id", onDelete: .cascade))
            .field("joined_at", .datetime)
            .unique(on: "chat_room_id", "user_id")
            .create()
    }
    
    func revert(on database: any Database) async throws {
        try await database.schema("chat_room_users").delete()
    }
}
