import Foundation
import SwiftUI

enum AppearancePreference: String, Codable, Hashable, CaseIterable {
    case system
    case light
    case dark

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct CollectorPreferences: Codable, Hashable {
    var hapticsEnabled: Bool
    var currencyCode: String
    var appearance: AppearancePreference
    var signedInWithApple: Bool
    var signedInWithGoogle: Bool
    /// Note tags the collector made. Offered on every watch they add.
    var customNoteTags: [String] = []
    /// Set the first time a free collector sees the collection total. Nil means the reveal is still unused.
    var collectionValueRevealedAt: Date? = nil

    static let `default` = CollectorPreferences(
        hapticsEnabled: true,
        currencyCode: "USD",
        appearance: .system,
        signedInWithApple: false,
        signedInWithGoogle: false
    )

    enum CodingKeys: String, CodingKey {
        case hapticsEnabled
        case currencyCode
        case appearance
        case signedInWithApple
        case signedInWithGoogle
        case customNoteTags
        case collectionValueRevealedAt
    }

    init(
        hapticsEnabled: Bool,
        currencyCode: String,
        appearance: AppearancePreference,
        signedInWithApple: Bool,
        signedInWithGoogle: Bool
    ) {
        self.hapticsEnabled = hapticsEnabled
        self.currencyCode = currencyCode
        self.appearance = appearance
        self.signedInWithApple = signedInWithApple
        self.signedInWithGoogle = signedInWithGoogle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        hapticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) ?? "USD"
        appearance = try container.decodeIfPresent(AppearancePreference.self, forKey: .appearance) ?? .system
        signedInWithApple = try container.decodeIfPresent(Bool.self, forKey: .signedInWithApple) ?? false
        signedInWithGoogle = try container.decodeIfPresent(Bool.self, forKey: .signedInWithGoogle) ?? false
        customNoteTags = try container.decodeIfPresent([String].self, forKey: .customNoteTags) ?? []
        collectionValueRevealedAt = try container.decodeIfPresent(Date.self, forKey: .collectionValueRevealedAt)
    }
}
