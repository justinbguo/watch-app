import SwiftUI

/// Text whose `@username`s open that collector. Handles nobody owns stay plain.
struct MentionText: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var router: SocialRouter
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(attributed)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == Self.scheme, let id = url.host().flatMap(UUID.init(uuidString:)) else {
                    return .systemAction
                }
                Haptics.lightImpact()
                router.open(.collector(id))
                return .handled
            })
    }

    private static let scheme = "timebox-collector"

    private var attributed: AttributedString {
        var result = AttributedString(text)
        for match in Mentions.matches(in: text) {
            guard
                let collector = appState.collector(handle: match.handle),
                let range = Range(match.range, in: result)
            else { continue }
            result[range].link = URL(string: "\(Self.scheme)://\(collector.id.uuidString)")
            result[range].foregroundColor = AppTheme.Color.accent
        }
        return result
    }
}
