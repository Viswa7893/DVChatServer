//
//  ChatController.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Vapor
import Fluent
import Network

struct ChatController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let api = routes.grouped("api")
        
        // Protected routes - require authentication
        let protected = api.grouped(UserPayload.authenticator(), UserPayload.guardMiddleware())
        
        // Users
        protected.get("users", use: getAllUsers)
        protected.get("users", ":userID", use: getUser)
        
        // Chat Rooms
        protected.get("chat-rooms", use: getChatRooms)
        protected.post("chat-rooms", use: createChatRoom)
        protected.get("chat-rooms", ":chatRoomID", use: getChatRoom)
        
        // Messages
        protected.get("chat-rooms", ":chatRoomID", "messages", use: getMessages)
        protected.post("messages", use: sendMessage)
    }
    
    // MARK: - Users
    
    func getAllUsers(req: Request) async throws -> [UserPublicDTO] {
        let payload = try req.auth.require(UserPayload.self)
        
        // Get all users except the current user
        let users = try await User.query(on: req.db)
            .filter(\.$id != payload.userId)
            .all()
        
        return users.map { UserPublicDTO(from: $0) }
    }
    
    func getUser(req: Request) async throws -> UserPublicDTO {
        guard let userID = req.parameters.get("userID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid user ID")
        }
        
        guard let user = try await User.find(userID, on: req.db) else {
            throw Abort(.notFound, reason: "User not found")
        }
        
        return UserPublicDTO(from: user)
    }
    
    // MARK: - Chat Rooms
    
    func getChatRooms(req: Request) async throws -> [ChatRoomDTO] {
        let payload = try req.auth.require(UserPayload.self)
        
        guard let currentUser = try await User.find(payload.userId, on: req.db) else {
            throw Abort(.notFound, reason: "User not found")
        }
        
        // Get all chat rooms for this user
        let chatRooms = try await currentUser.$chatRooms.query(on: req.db).all()
        
        var chatRoomDTOs: [ChatRoomDTO] = []
        
        for chatRoom in chatRooms {
            // Load participants
            let participants = try await chatRoom.$users.query(on: req.db).all()
            
            // Get last message
            let lastMessage = try await chatRoom.$messages.query(on: req.db)
                .sort(\.$createdAt, .descending)
                .first()
            
            chatRoomDTOs.append(ChatRoomDTO(
                from: chatRoom,
                participants: participants,
                lastMessage: lastMessage
            ))
        }
        
        return chatRoomDTOs
    }
    
    func createChatRoom(req: Request) async throws -> ChatRoomDTO {
        let payload = try req.auth.require(UserPayload.self)
        let createRequest = try req.content.decode(CreateChatRoomRequest.self)
        
        guard let currentUser = try await User.find(payload.userId, on: req.db) else {
            throw Abort(.notFound, reason: "Current user not found")
        }
        
        guard let otherUser = try await User.find(createRequest.participantId, on: req.db) else {
            throw Abort(.notFound, reason: "Participant not found")
        }
        
        // Check if chat room already exists between these two users
        let existingChatRooms = try await currentUser.$chatRooms.query(on: req.db)
            .filter(\.$isGroup == false)
            .all()
        
        for chatRoom in existingChatRooms {
            let participants = try await chatRoom.$users.query(on: req.db).all()
            let participantIds = participants.map { $0.id! }
            
            if participantIds.contains(currentUser.id!) && participantIds.contains(otherUser.id!) {
                // Chat room already exists
                return ChatRoomDTO(from: chatRoom, participants: participants)
            }
        }
        
        // Create new chat room
        let chatRoom = ChatRoom(isGroup: false)
        try await chatRoom.save(on: req.db)
        
        // Add participants
        let chatRoomUser1 = ChatRoomUser(chatRoomID: chatRoom.id!, userID: currentUser.id!)
        let chatRoomUser2 = ChatRoomUser(chatRoomID: chatRoom.id!, userID: otherUser.id!)
        
        try await chatRoomUser1.save(on: req.db)
        try await chatRoomUser2.save(on: req.db)
        
        return ChatRoomDTO(from: chatRoom, participants: [currentUser, otherUser])
    }
    
    func getChatRoom(req: Request) async throws -> ChatRoomDTO {
        guard let chatRoomID = req.parameters.get("chatRoomID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid chat room ID")
        }
        
        guard let chatRoom = try await ChatRoom.find(chatRoomID, on: req.db) else {
            throw Abort(.notFound, reason: "Chat room not found")
        }
        
        let participants = try await chatRoom.$users.query(on: req.db).all()
        let lastMessage = try await chatRoom.$messages.query(on: req.db)
            .sort(\.$createdAt, .descending)
            .first()
        
        return ChatRoomDTO(from: chatRoom, participants: participants, lastMessage: lastMessage)
    }
    
    // MARK: - Messages
    
    func getMessages(req: Request) async throws -> [MessageDTO] {
        guard let chatRoomID = req.parameters.get("chatRoomID", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid chat room ID")
        }
        
        let messages = try await Message.query(on: req.db)
            .filter(\.$chatRoom.$id == chatRoomID)
            .with(\.$sender)
            .sort(\.$createdAt, .ascending)
            .all()
        
        return messages.map { message in
            MessageDTO(from: message, senderName: message.sender.name)
        }
    }
    
    func sendMessage(req: Request) async throws -> MessageDTO {
        let payload = try req.auth.require(UserPayload.self)
        let sendRequest = try req.content.decode(SendMessageRequest.self)
        
        guard let sender = try await User.find(payload.userId, on: req.db) else {
            throw Abort(.notFound, reason: "Sender not found")
        }
        
        guard let _ = try await ChatRoom.find(sendRequest.chatRoomId, on: req.db) else {
            throw Abort(.notFound, reason: "Chat room not found")
        }
        
        // Create message
        let message = Message(
            content: sendRequest.content,
            senderID: sender.id!,
            chatRoomID: sendRequest.chatRoomId
        )
        
        try await message.save(on: req.db)
        
        return MessageDTO(from: message, senderName: sender.name)
    }
}

