//
//  CreateMessage.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Fluent

struct CreateMessage: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema("messages")
            .id()
            .field("content", .string, .required)
            .field("sender_id", .uuid, .required, .references("users", "id", onDelete: .cascade))
            .field("chat_room_id", .uuid, .required, .references("chat_rooms", "id", onDelete: .cascade))
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()
    }
    
    func revert(on database: any Database) async throws {
        try await database.schema("messages").delete()
    }
}
