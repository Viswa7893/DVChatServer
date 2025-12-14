//
//  WebSocketController.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//

import Vapor
import JWT
import FluentKit

actor WebSocketManager {
    static let shared = WebSocketManager()
    
    // Track connected users: [userId: WebSocket]
    private var connections: [UUID: WebSocket] = [:]
    
    func addConnection(userId: UUID, socket: WebSocket) {
        connections[userId] = socket
        print("✅ User \(userId) connected. Total connections: \(connections.count)")
    }
    
    func removeConnection(userId: UUID) {
        connections.removeValue(forKey: userId)
        print("🔌 User \(userId) disconnected. Total connections: \(connections.count)")
    }
    
    func send(to userId: UUID, message: String) {
        connections[userId]?.send(message)
    }
    
    func send(to userIds: [UUID], message: String) {
        for userId in userIds {
            connections[userId]?.send(message)
        }
    }
    
    func broadcast(message: String, except userId: UUID? = nil) {
        for (connectedUserId, socket) in connections {
            if connectedUserId != userId {
                socket.send(message)
            }
        }
    }
    
    func isUserConnected(_ userId: UUID) -> Bool {
        return connections[userId] != nil
    }
}

struct WebSocketController: RouteCollection {
    
    func boot(routes: any RoutesBuilder) throws {
        routes.webSocket("ws", onUpgrade: handleWebSocket)
    }
    
    func handleWebSocket(req: Request, ws: WebSocket) {
        print("🔌 New WebSocket connection from: \(req.remoteAddress?.description ?? "unknown")")
        
        // Use actor to safely manage state
        let connectionState = ConnectionState()
        
        ws.onText { ws, text in
            Task {
                do {
                    guard let data = text.data(using: .utf8),
                          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let type = json["type"] as? String else {
                        print("⚠️ Invalid JSON")
                        return
                    }
                    
                    switch type {
                    case "auth":
                        // Authenticate WebSocket connection
                        guard let token = json["token"] as? String else {
                            try await ws.send(errorMessage("Missing token"))
                            try await ws.close()
                            return
                        }
                        
                        do {
                            let payload = try req.jwt.verify(token, as: UserPayload.self)
                            await connectionState.setUserId(payload.userId)
                            
                            // Mark user as online
                            if let user = try await User.find(payload.userId, on: req.db) {
                                user.isOnline = true
                                user.lastSeen = Date()
                                try await user.save(on: req.db)
                            }
                            
                            // Register connection
                            await WebSocketManager.shared.addConnection(userId: payload.userId, socket: ws)
                            
                            // Send success
                            try await ws.send(successMessage("Authenticated successfully"))
                            
                            print("✅ User \(payload.userId) authenticated")
                            
                        } catch {
                            try await ws.send(errorMessage("Invalid token"))
                            try await ws.close()
                        }
                        
                    case "message":
                        guard let userId = await connectionState.getUserId() else {
                            try await ws.send(errorMessage("Not authenticated"))
                            return
                        }
                        
                        guard let content = json["content"] as? String,
                              let chatRoomIdString = json["chatRoomId"] as? String,
                              let chatRoomId = UUID(uuidString: chatRoomIdString) else {
                            try await ws.send(errorMessage("Invalid message data"))
                            return
                        }
                        
                        // Save message to database
                        let message = Message(
                            content: content,
                            senderID: userId,
                            chatRoomID: chatRoomId
                        )
                        try await message.save(on: req.db)
                        
                        // Load sender info
                        guard let sender = try await User.find(userId, on: req.db) else {
                            try await ws.send(errorMessage("Sender not found"))
                            return
                        }
                        
                        // Get chat room participants
                        guard let chatRoom = try await ChatRoom.find(chatRoomId, on: req.db) else {
                            try await ws.send(errorMessage("Chat room not found"))
                            return
                        }
                        
                        let participants = try await chatRoom.$users.query(on: req.db).all()
                        let participantIds = participants.map { $0.id! }
                        
                        // Prepare message to send
                        let messageDTO: [String: Any] = [
                            "type": "message",
                            "id": message.id!.uuidString,
                            "senderId": userId.uuidString,
                            "senderName": sender.name,
                            "content": content,
                            "chatRoomId": chatRoomId.uuidString,
                            "timestamp": ISO8601DateFormatter().string(from: message.createdAt!)
                        ]
                        
                        if let messageData = try? JSONSerialization.data(withJSONObject: messageDTO),
                           let messageString = String(data: messageData, encoding: .utf8) {
                            // Send to all participants in the chat room
                            await WebSocketManager.shared.send(to: participantIds, message: messageString)
                        }
                        
                    case "typing":
                        guard let userId = await connectionState.getUserId() else {
                            try await ws.send(errorMessage("Not authenticated"))
                            return
                        }
                        
                        guard let chatRoomIdString = json["chatRoomId"] as? String,
                              let chatRoomId = UUID(uuidString: chatRoomIdString),
                              let isTyping = json["isTyping"] as? Bool else {
                            return
                        }
                        
                        // Get chat room participants
                        guard let chatRoom = try await ChatRoom.find(chatRoomId, on: req.db) else {
                            return
                        }
                        
                        let participants = try await chatRoom.$users.query(on: req.db).all()
                        let participantIds = participants.map { $0.id! }.filter { $0 != userId }
                        
                        // Send typing indicator to other participants
                        let typingDTO: [String: Any] = [
                            "type": "typing",
                            "userId": userId.uuidString,
                            "chatRoomId": chatRoomId.uuidString,
                            "isTyping": isTyping
                        ]
                        
                        if let typingData = try? JSONSerialization.data(withJSONObject: typingDTO),
                           let typingString = String(data: typingData, encoding: .utf8) {
                            await WebSocketManager.shared.send(to: participantIds, message: typingString)
                        }
                        
                    default:
                        print("⚠️ Unknown message type: \(type)")
                    }
                    
                } catch {
                    print("❌ Error handling WebSocket message: \(error)")
                    try await ws.send(errorMessage("Internal server error"))
                }
            }
        }
        
        ws.onClose.whenComplete { _ in
            Task {
                if let userId = await connectionState.getUserId() {
                    await WebSocketManager.shared.removeConnection(userId: userId)
                    
                    // Mark user as offline
                    do {
                        if let user = try await User.find(userId, on: req.db) {
                            user.isOnline = false
                            user.lastSeen = Date()
                            try await user.save(on: req.db)
                        }
                    } catch {
                        print("❌ Error updating user status on disconnect: \(error)")
                    }
                }
                print("🔌 WebSocket closed")
            }
        }
    }
    
    private func successMessage(_ message: String) -> String {
        let json: [String: Any] = ["type": "success", "message": message]
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let string = String(data: data, encoding: .utf8) else {
            return "{\"type\":\"success\"}"
        }
        return string
    }
    
    private func errorMessage(_ message: String) -> String {
        let json: [String: Any] = ["type": "error", "message": message]
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let string = String(data: data, encoding: .utf8) else {
            return "{\"type\":\"error\"}"
        }
        return string
    }
}

// Actor to safely manage connection state
actor ConnectionState {
    private var userId: UUID?
    
    func setUserId(_ id: UUID) {
        self.userId = id
    }
    
    func getUserId() -> UUID? {
        return userId
    }
}
