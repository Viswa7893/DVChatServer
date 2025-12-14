//import Vapor
//
//// configures your application
//public func configure(_ app: Application) async throws {
//    // uncomment to serve files from /Public folder
//    // app.middleware.use(FileMiddleware(publicDirectory: app.directory.publicDirectory))
//
//    // register routes
//    try routes(app)
//}

import Vapor
import Fluent
import FluentSQLiteDriver
import JWT

public func configure(_ app: Application) async throws {
    
    // JWT Configuration
    // In production, use environment variable: export JWT_SECRET="your-secret-key"
    let jwtSecret = Environment.get("JWT_SECRET") ?? "your-secret-key-change-in-production"
    app.jwt.signers.use(.hs256(key: jwtSecret))
    
    // CORS configuration
    let corsConfiguration = CORSMiddleware.Configuration(
        allowedOrigin: .all,
        allowedMethods: [.GET, .POST, .PUT, .OPTIONS, .DELETE, .PATCH],
        allowedHeaders: [.accept, .authorization, .contentType, .origin, .xRequestedWith, .userAgent, .accessControlAllowOrigin]
    )
    app.middleware.use(CORSMiddleware(configuration: corsConfiguration), at: .beginning)
    
    // Database configuration
    app.databases.use(.sqlite(.file("chat.sqlite")), as: .sqlite)
    
    // Migrations - ORDER MATTERS!
    app.migrations.add(CreateUser())           // Create users table first
    app.migrations.add(CreateChatRoom())       // Create chat_rooms table
    app.migrations.add(CreateChatRoomUser())   // Create pivot table (depends on users and chat_rooms)
    app.migrations.add(CreateMessage())        // Create messages table (depends on users and chat_rooms)
    
    // Auto-migrate
    try await app.autoMigrate()
    
    print("✅ Database migrated successfully")
    
    // Register routes
    try routes(app)
}
