import Foundation

/// First-week steps. The onboarding plan previews them and Collection shows the next one.
/// Every step reads from saved data, so none can be checked off without doing it.
struct SetupChecklist: Equatable {
    struct Progress: Equatable {
        var ownedCount = 0
        var hasCost = false
        var hasBoxOrPapers = false
        var savedCount = 0
        var hasTargetPrice = false
        var wearCount = 0
    }

    enum Step: String, Identifiable {
        case valueFirstWatch
        case saveFirstWatch
        case addOwnedWatch
        case addSecondWatch
        case addCost
        case saveWishlistWatch
        case setTargetPrice
        case addBoxAndPapers
        case logWear

        var id: String { rawValue }
    }

    struct Item: Identifiable, Equatable {
        var step: Step
        var title: String
        var isDone: Bool

        var id: Step { step }
    }

    var items: [Item]

    var doneCount: Int { items.filter(\.isDone).count }
    var next: Item? { items.first { !$0.isDone } }

    static func make(
        intent: WatchIntent,
        goal: CollectorGoal?,
        firstWatchName: String,
        progress: Progress
    ) -> SetupChecklist {
        var items: [Item]
        switch intent {
        case .own:
            items = [
                Item(step: .valueFirstWatch, title: "Value your \(firstWatchName)", isDone: true),
                goalItem(goal, progress: progress),
                Item(step: .addSecondWatch, title: "Add a second watch", isDone: progress.ownedCount >= 2)
            ]
        case .want:
            items = [
                Item(step: .saveFirstWatch, title: "Save a \(firstWatchName)", isDone: true),
                Item(step: .setTargetPrice, title: "Set your target price", isDone: progress.hasTargetPrice),
                Item(step: .addOwnedWatch, title: "Add a watch you own", isDone: progress.ownedCount >= 1)
            ]
        }
        items.append(Item(step: .logWear, title: "Log a watch you wear", isDone: progress.wearCount >= 1))
        return SetupChecklist(items: items)
    }

    private static func goalItem(_ goal: CollectorGoal?, progress: Progress) -> Item {
        switch goal {
        case .trackValue, nil:
            return Item(step: .addCost, title: "Add what you paid", isDone: progress.hasCost)
        case .fairPrice:
            return Item(step: .saveWishlistWatch, title: "Save a watch you’re pricing", isDone: progress.savedCount >= 1)
        case .nextGrail:
            return Item(step: .saveWishlistWatch, title: "Save your next grail", isDone: progress.savedCount >= 1)
        case .boxAndPapers:
            return Item(step: .addBoxAndPapers, title: "Record its box and papers", isDone: progress.hasBoxOrPapers)
        }
    }
}
