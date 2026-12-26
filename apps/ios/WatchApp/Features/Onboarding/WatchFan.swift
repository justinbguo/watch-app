import SwiftUI

/// Watches fanned like a hand of cards. Tap or swipe to bring the next one forward.
struct WatchFan: View {
    let watches: [SampleWatchReference]
    @Binding var front: Int
    /// How many watches show on each side of the front one.
    var reach = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(Array(watches.enumerated()), id: \.element.id) { index, watch in
                    let place = place(of: index)
                    let depth = CGFloat(abs(place))
                    CatalogWatchArtwork(sample: watch, size: proxy.size.height)
                        .shadow(color: .black.opacity(0.45), radius: 16, y: 12)
                        .brightness(-0.14 * depth)
                        .scaleEffect(1 - 0.16 * depth)
                        .rotationEffect(.degrees(isOpen ? Double(place) * 9 : 0), anchor: .bottom)
                        .offset(x: isOpen ? CGFloat(place) * proxy.size.width * 0.25 / (1 + 0.24 * CGFloat(reach - 1)) : 0)
                        .opacity(abs(place) > reach ? 0 : 1)
                        .zIndex(-Double(depth))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .onTapGesture { step(1) }
        .gesture(
            DragGesture(minimumDistance: 16).onEnded { value in
                guard abs(value.translation.width) > 32,
                      abs(value.translation.width) > abs(value.translation.height) else { return }
                step(value.translation.width < 0 ? 1 : -1)
            }
        )
        .onAppear {
            guard !isOpen else { return }
            if reduceMotion || LaunchConfiguration.isUITestMode {
                isOpen = true
            } else {
                withAnimation(AppTheme.Motion.reveal.delay(0.15)) { isOpen = true }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue(watches[front].displayName)
        .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }

    /// Slot from the center: 0 is in front, then 1, -1, 2.
    private func place(of index: Int) -> Int {
        let distance = (index - front + watches.count) % watches.count
        return distance <= watches.count / 2 ? distance : distance - watches.count
    }

    private func step(_ offset: Int) {
        guard watches.count > 1 else { return }
        Haptics.selection()
        withAnimation(AppTheme.Motion.resolved(AppTheme.Motion.morph, reduceMotion: reduceMotion)) {
            front = (front + offset + watches.count) % watches.count
        }
    }
}
