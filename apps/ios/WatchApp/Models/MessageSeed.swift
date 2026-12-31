import Foundation

/// Realistic collector conversations used by the in-memory mock store.
enum MessageSeed {
    static let mayaThreadID = UUID(uuidString: "00000000-0000-0000-0000-00000000c001")!
    static let julianThreadID = UUID(uuidString: "00000000-0000-0000-0000-00000000c002")!
    static let elenaThreadID = UUID(uuidString: "00000000-0000-0000-0000-00000000c003")!
    static let noahThreadID = UUID(uuidString: "00000000-0000-0000-0000-00000000c004")!

    struct SeededInbox {
        var threads: [MessageThread]
        var messagesByThread: [UUID: [DirectMessage]]
    }

    static func inbox(currentUserID: UUID, now: Date = Date()) -> SeededInbox {
        let maya = thread(
            id: mayaThreadID,
            collector: MessageCollector(id: FeedSeed.mayaID, displayName: "Maya Chen", handle: "@maya.wrist"),
            unreadCount: 1,
            now: now,
            lines: [
                line("00000000-0000-0000-0000-00000000e001", FeedSeed.mayaID, "Hey, still dailying that no-date?", 30),
                line("00000000-0000-0000-0000-00000000e002", currentUserID, "Yes. The bracelet finally settled after a week.", 18),
                line("00000000-0000-0000-0000-00000000e003", FeedSeed.mayaID, "If you ever want to compare notes this weekend, I'm around.", 2)
            ]
        )
        let julian = thread(
            id: julianThreadID,
            collector: MessageCollector(id: FeedSeed.julianID, displayName: "Julian Park", handle: "@julian.collects"),
            unreadCount: 0,
            now: now,
            watchContext: MessageWatchContext.from(sample: SampleWatchCatalog.omegaSpeedmaster),
            lines: [
                line("00000000-0000-0000-0000-00000000e011", FeedSeed.julianID, "Hesalite or sapphire for a first Moonwatch?", 14),
                line("00000000-0000-0000-0000-00000000e012", currentUserID, "Hesalite. The acrylic is the whole point.", 8)
            ]
        )
        let elena = thread(
            id: elenaThreadID,
            collector: MessageCollector(id: FeedSeed.elenaID, displayName: "Elena Rossi", handle: "@elena.daily"),
            unreadCount: 1,
            now: now,
            lines: [
                line("00000000-0000-0000-0000-00000000e021", FeedSeed.elenaID, "Coffee this week? I want to hear what you're hunting.", 5)
            ]
        )
        let noah = thread(
            id: noahThreadID,
            collector: MessageCollector(id: FeedSeed.noahID, displayName: "Noah Alvarez", handle: "@noah.keeps"),
            unreadCount: 0,
            now: now,
            lines: [
                line("00000000-0000-0000-0000-00000000e031", FeedSeed.noahID, "Medium or large if you already wear something dressy?", 28),
                line("00000000-0000-0000-0000-00000000e032", currentUserID, "Medium. The square case already reads larger.", 26)
            ]
        )

        let seeded = [maya, julian, elena, noah]
        var messagesByThread: [UUID: [DirectMessage]] = [:]
        for item in seeded {
            messagesByThread[item.thread.id] = item.messages
        }
        return SeededInbox(
            threads: seeded.map(\.thread).sorted { $0.lastMessageAt > $1.lastMessageAt },
            messagesByThread: messagesByThread
        )
    }

    private struct SeedLine {
        var id: UUID
        var senderID: UUID
        var body: String
        var hoursAgo: Int
    }

    private static func line(_ id: String, _ senderID: UUID, _ body: String, _ hoursAgo: Int) -> SeedLine {
        SeedLine(
            id: UUID(uuidString: id)!,
            senderID: senderID,
            body: body,
            hoursAgo: hoursAgo
        )
    }

    private static func thread(
        id: UUID,
        collector: MessageCollector,
        unreadCount: Int,
        now: Date,
        watchContext: MessageWatchContext? = nil,
        lines: [SeedLine]
    ) -> (thread: MessageThread, messages: [DirectMessage]) {
        let messages = lines.map { line in
            DirectMessage(
                id: line.id,
                threadID: id,
                senderID: line.senderID,
                body: line.body,
                createdAt: Calendar.current.date(byAdding: .hour, value: -line.hoursAgo, to: now) ?? now
            )
        }
        let last = messages.last
        let lastAt = last?.createdAt ?? now
        let thread = MessageThread(
            id: id,
            collector: collector,
            watchContext: watchContext,
            unreadCount: unreadCount,
            lastMessagePreview: last?.body ?? "",
            lastMessageAt: lastAt,
            createdAt: messages.first?.createdAt ?? lastAt,
            updatedAt: lastAt
        )
        return (thread, messages)
    }
}
