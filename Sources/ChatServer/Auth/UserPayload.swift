//
//  UserPayload.swift
//  ChatServer
//
//  Created by Durga Viswanadh on 14/12/25.
//


import Vapor
import JWT

struct UserPayload: JWTPayload, Authenticatable {
    // JWT claims
    var exp: ExpirationClaim
    var userId: UUID
    var email: String
    
    func verify(using signer: JWTSigner) throws {
        try exp.verifyNotExpired()
    }
}
