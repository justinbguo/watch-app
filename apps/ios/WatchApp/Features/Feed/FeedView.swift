import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            Group {
                if appState.isFeedUnlocked {
                    unlockedFeed
                } else {
                    FeedUnlockGateView(joinedCount: appState.acceptedInviteCount)
                }
            }
            .background(Tokens.Color.background)
            .navigationTitle("Feed")
        }
    }

    private var unlockedFeed: some View {
        Group {
            if appState.feedPosts.isEmpty {
                EmptyState(
                    title: "No takes yet",
                    message: "Post a rating and a short note after you unlock the feed.",
                    actionTitle: nil,
                    action: nil
                )
            } else {
                List(appState.feedPosts) { post in
                    VStack(alignment: .leading, spacing: Tokens.Space.xs) {
                        if let rating = post.rating {
                            Text("Rating \(rating)/10")
                                .font(Tokens.Typography.caption)
                                .foregroundStyle(Tokens.Color.textSecondary)
                        }
                        Text(post.description ?? "")
                            .font(Tokens.Typography.body)
                    }
                }
            }
        }
    }
}
