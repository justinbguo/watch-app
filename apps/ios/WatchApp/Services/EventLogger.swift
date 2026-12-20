import Foundation

final class EventLogger {
    private(set) var events: [AnalyticsEvent]
    private let persist: ([AnalyticsEvent]) -> Void

    init(events: [AnalyticsEvent] = [], persist: @escaping ([AnalyticsEvent]) -> Void) {
        self.events = events
        self.persist = persist
    }

    func track(_ event: AnalyticsEvent) {
        events.append(event)
        persist(events)
        #if DEBUG
        print("event \(event.name) \(event.properties)")
        #endif
    }

    func replace(_ events: [AnalyticsEvent]) {
        self.events = events
    }
}
