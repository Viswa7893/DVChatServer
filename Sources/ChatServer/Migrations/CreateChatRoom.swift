//
//  CreateChatRoom.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Fluent

struct CreateChatRoom: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema("chat_rooms")
            .id()
            .field("name", .string)
            .field("is_group", .bool, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()
    }
    
    func revert(on database: any Database) async throws {
        try await database.schema("chat_rooms").delete()
    }
}
