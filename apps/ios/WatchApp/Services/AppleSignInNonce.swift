import CryptoKit
import Foundation
import Security

/// Payload produced by Sign in with Apple (or the Personal Team local fallback).
struct AppleSignInPayload: Equatable, Sendable {
    let idToken: String?
    let nonce: String?
    let fullName: String?

    init(idToken: String? = nil, nonce: String? = nil, fullName: String? = nil) {
        self.idToken = idToken
        self.nonce = nonce
        self.fullName = fullName
    }
}

/// Cryptographic nonce helper for Sign in with Apple + Supabase GoTrue ID-token verification.
enum AppleSignInNonce {
    private static let charset: [Character] = Array(
        "0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._"
    )

    static func random(length: Int = 32) -> String {
        precondition(length > 0)
        var result = ""
        result.reserveCapacity(length)

        while result.count < length {
            var randomBytes = [UInt8](repeating: 0, count: 16)
            let status = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
            guard status == errSecSuccess else {
                // Fallback to UUID-backed entropy if SecRandomCopyBytes fails.
                return UUID().uuidString.replacingOccurrences(of: "-", with: "")
            }
            for byte in randomBytes where result.count < length {
                let index = Int(byte)
                if index < charset.count {
                    result.append(charset[index])
                }
            }
        }
        return result
    }

    static func sha256(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
