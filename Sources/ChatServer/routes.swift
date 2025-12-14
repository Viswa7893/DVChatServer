//import Vapor
//
//func routes(_ app: Application) throws {
//app.get { req async in
//        "It works!"
//    }
//
//    app.get("hello") { req async -> String in
//        "Hello, world!"
//    }
//}

import Vapor

func routes(_ app: Application) throws {
    
    // Health check
    app.get("health") { req async -> HealthResponse in
        return HealthResponse(
            status: "ok",
            timestamp: ISO8601DateFormatter().string(from: Date()),
            version: "1.0.0"
        )
    }
    
    // Welcome route
    app.get { req async -> String in
        return """
        🚀 ChatServer API
        
        Available endpoints:
        
        Authentication:
        - POST /api/auth/register
        - POST /api/auth/login
        - GET  /api/auth/me (protected)
        - POST /api/auth/logout (protected)
        
        Users:
        - GET  /api/users (protected)
        - GET  /api/users/:id (protected)
        
        Chat Rooms:
        - GET  /api/chat-rooms (protected)
        - POST /api/chat-rooms (protected)
        - GET  /api/chat-rooms/:id (protected)
        
        Messages:
        - GET  /api/chat-rooms/:id/messages (protected)
        - POST /api/messages (protected)
        
        WebSocket:
        - WS   /ws
        """
    }
    
    // Register controllers
    try app.register(collection: AuthController())
    try app.register(collection: ChatController())
    try app.register(collection: WebSocketController())
    
    print("✅ Routes registered")
}

// Health response model
struct HealthResponse: Content {
    let status: String
    let timestamp: String
    let version: String
}
