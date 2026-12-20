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
        .preferredColorScheme(appState.preferences.appearance.colorScheme)
        .sheet(isPresented: notificationBinding) {
            NotificationPromptView()
                .presentationDetents([.medium])
        }
        .sheet(item: paywallBinding) { placement in
            PaywallView(placement: placement, onFinished: {
                appState.paywallPlacement = nil
            })
            .interactiveDismissDisabled(true)
        }
    }

    private var notificationBinding: Binding<Bool> {
        Binding(
            get: { appState.showNotificationPrompt && !appState.shouldShowOnboarding },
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
