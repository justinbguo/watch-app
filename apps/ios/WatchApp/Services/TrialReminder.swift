import Foundation
import UserNotifications

/// The one notification TimeBox sends: two days before a free trial turns into a paid plan.
enum TrialReminder {
    static let leadDays = 2
    static let identifier = "trial-ending"

    enum Outcome: Equatable {
        case scheduled
        case alreadyScheduled
        case notAllowed
        case notNeeded
    }

    static func fireDate(trialEndsAt: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: -leadDays, to: trialEndsAt)
    }

    static func title() -> String {
        "Your free trial ends in \(leadDays) days"
    }

    static func body(for state: EntitlementState) -> String? {
        guard let endsAt = state.trialEndsAt, let pricing = PricingCatalog.pricing(for: state.plan) else { return nil }
        let price = pricing.offerPricing(state.offer)
        let amount = pricing.period == .monthly ? price.monthlyDisplay : price.annualDisplay
        return "\(pricing.displayName) starts \(shortDate(endsAt)) at \(amount). Cancel at least a day before in Apple ID settings and pay nothing."
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// Asking again after a denial returns `false` with no system dialog.
    static func requestPermission() async -> Bool {
        guard isLive else { return true }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func schedule(for state: EntitlementState, now: Date = Date()) async -> Outcome {
        guard state.status == .trialing, let endsAt = state.trialEndsAt,
              let fireDate = fireDate(trialEndsAt: endsAt), fireDate > now,
              let body = body(for: state) else { return .notNeeded }
        guard isLive else { return .scheduled }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return .notAllowed }

        let content = UNMutableNotificationContent()
        content.title = title()
        content.body = body
        content.sound = .default
        let isPending = await center.pendingNotificationRequests().contains {
            $0.identifier == identifier && $0.content.body == body
        }
        guard !isPending else { return .alreadyScheduled }
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
            return .scheduled
        } catch {
            return .notAllowed
        }
    }

    static func cancel() {
        guard isLive else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    /// Tests never touch the system notification center.
    private static var isLive: Bool {
        !LaunchConfiguration.isUITestMode && NSClassFromString("XCTestCase") == nil
    }
}
