//
//  AuthController.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//


import Vapor
import Fluent
import JWT

struct AuthController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let auth = routes.grouped("api", "auth")
        
        auth.post("register", use: register)
        auth.post("login", use: login)
        
        // Protected routes
        let protected = auth.grouped(UserPayload.authenticator(), UserPayload.guardMiddleware())
        protected.get("me", use: getCurrentUser)
        protected.post("logout", use: logout)
    }
    
    // MARK: - Register
    func register(req: Request) async throws -> LoginResponse {
        let registerRequest = try req.content.decode(RegisterRequest.self)
        
        // Validate input
        guard !registerRequest.name.isEmpty else {
            throw Abort(.badRequest, reason: "Name cannot be empty")
        }
        
        guard registerRequest.email.contains("@") else {
            throw Abort(.badRequest, reason: "Invalid email format")
        }
        
        guard registerRequest.password.count >= 6 else {
            throw Abort(.badRequest, reason: "Password must be at least 6 characters")
        }
        
        // Check if user already exists
        if let _ = try await User.query(on: req.db)
            .filter(\.$email == registerRequest.email)
            .first() {
            throw Abort(.conflict, reason: "Email already registered")
        }
        
        // Hash password
        let passwordHash = try Bcrypt.hash(registerRequest.password)
        
        // Create user
        let user = User(
            name: registerRequest.name,
            email: registerRequest.email,
            passwordHash: passwordHash
        )
        
        try await user.save(on: req.db)
        
        print("✅ New user registered: \(user.name) (\(user.id!.uuidString))")
        
        // Broadcast user registration to all connected WebSocket clients
        Task {
            let registrationMessage: [String: Any] = [
                "type": "userRegistered",
                "userId": user.id!.uuidString,
                "userName": user.name
            ]
            
            if let jsonData = try? JSONSerialization.data(withJSONObject: registrationMessage),
               let jsonString = String(data: jsonData, encoding: .utf8) {
                await WebSocketManager.shared.broadcast(message: jsonString)
                print("📢 Broadcasted user registration to all clients")
            }
        }
        
        // Generate JWT token
        let token = try generateToken(for: user, on: req)
        
        return LoginResponse(
            user: UserDTO(from: user),
            token: token
        )
    }
    
    // MARK: - Login
    func login(req: Request) async throws -> LoginResponse {
        let loginRequest = try req.content.decode(LoginRequest.self)
        
        // Find user by email
        guard let user = try await User.query(on: req.db)
            .filter(\.$email == loginRequest.email)
            .first() else {
            throw Abort(.unauthorized, reason: "Invalid email or password")
        }
        
        // Verify password
        guard try Bcrypt.verify(loginRequest.password, created: user.passwordHash) else {
            throw Abort(.unauthorized, reason: "Invalid email or password")
        }
        
        // Update online status
        user.isOnline = true
        user.lastSeen = Date()
        try await user.save(on: req.db)
        
        print("✅ User logged in: \(user.name) (\(user.id!.uuidString))")
        
        // Broadcast user online status
        Task {
            let statusMessage: [String: Any] = [
                "type": "userStatus",
                "userId": user.id!.uuidString,
                "isOnline": true
            ]
            
            if let jsonData = try? JSONSerialization.data(withJSONObject: statusMessage),
               let jsonString = String(data: jsonData, encoding: .utf8) {
                await WebSocketManager.shared.broadcast(message: jsonString)
                print("📢 Broadcasted user online status")
            }
        }
        
        // Generate JWT token
        let token = try generateToken(for: user, on: req)
        
        return LoginResponse(
            user: UserDTO(from: user),
            token: token
        )
    }
    
    // MARK: - Get Current User
    func getCurrentUser(req: Request) async throws -> UserDTO {
        let payload = try req.auth.require(UserPayload.self)
        
        guard let user = try await User.find(payload.userId, on: req.db) else {
            throw Abort(.notFound, reason: "User not found")
        }
        
        return UserDTO(from: user)
    }
    
    // MARK: - Logout
    func logout(req: Request) async throws -> HTTPStatus {
        let payload = try req.auth.require(UserPayload.self)
        
        guard let user = try await User.find(payload.userId, on: req.db) else {
            throw Abort(.notFound, reason: "User not found")
        }
        
        user.isOnline = false
        user.lastSeen = Date()
        try await user.save(on: req.db)
        
        print("📌 User logged out: \(user.name)")
        
        // Broadcast user offline status
        Task {
            let statusMessage: [String: Any] = [
                "type": "userStatus",
                "userId": user.id!.uuidString,
                "isOnline": false
            ]
            
            if let jsonData = try? JSONSerialization.data(withJSONObject: statusMessage),
               let jsonString = String(data: jsonData, encoding: .utf8) {
                await WebSocketManager.shared.broadcast(message: jsonString)
                print("📢 Broadcasted user offline status")
            }
        }
        
        return .ok
    }
    
    // MARK: - Helper Methods
    private func generateToken(for user: User, on req: Request) throws -> String {
        let payload = UserPayload(
            exp: .init(value: Date().addingTimeInterval(60 * 60 * 24 * 30)), // 30 days
            userId: user.id!,
            email: user.email
        )
        
        return try req.jwt.sign(payload)
    }
}
