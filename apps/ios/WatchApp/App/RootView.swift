import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if appState.shouldShowOnboarding {
                OnboardingFlowView()
            } else {
                RootTabView()
            }
        }
        .watchScreenBackground()
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            // Covers a collector who turned notifications on in Settings.
            appState.refreshTrialReminder()
        }
        // Onboarding is always dark, so its white buttons stand out in both modes.
        .preferredColorScheme(appState.shouldShowOnboarding ? .dark : appState.preferences.appearance.colorScheme)
        .customPopup(
            isPresented: notificationBinding,
            style: .card,
            accessibilityID: "notification-popup",
            closeAccessibilityID: "notification-popup-close",
            showsCloseButton: false
        ) {
            NotificationPromptView()
        }
        .customPopup(
            item: paywallBinding,
            style: .fullScreen,
            accessibilityID: "paywall-popup",
            closeAccessibilityID: "paywall-popup-close",
            showsCloseButton: false,
            allowsBackdropDismiss: false,
            allowsDragDismiss: false
        ) { placement in
            PaywallView(placement: placement, onFinished: {
                appState.paywallPlacement = nil
            })
        }
    }

    private var notificationBinding: Binding<Bool> {
        Binding(
            get: {
                appState.showNotificationPrompt && !appState.shouldShowOnboarding && appState.paywallPlacement == nil
            },
            set: { if !$0 { appState.dismissNotificationPrompt() } }
        )
    }

    private var paywallBinding: Binding<PaywallPlacement?> {
        Binding(
            get: { appState.shouldShowOnboarding ? nil : appState.paywallPlacement },
            set: { appState.paywallPlacement = $0 }
        )
    }
}
