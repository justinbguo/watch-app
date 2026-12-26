import SwiftUI

/// Scrolls a field into view inside the enclosing `EditTray`. A no-op elsewhere.
private struct TrayRevealKey: EnvironmentKey {
    static let defaultValue: (String) -> Void = { _ in }
}

private extension EnvironmentValues {
    var trayReveal: (String) -> Void {
        get { self[TrayRevealKey.self] }
        set { self[TrayRevealKey.self] = newValue }
    }
}

/// Bottom tray for short forms. Fields scroll; the title and the save button stay put.
struct EditTray<Content: View>: View {
    let title: String
    let saveTitle: String
    let titleID: String
    let closeID: String
    let saveID: String
    var onClose: () -> Void
    var onSave: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(AppTheme.Color.hairline)
                .frame(width: 36, height: 5)
                .padding(.top, AppTheme.Space.xs)
                .accessibilityHidden(true)

            HStack(spacing: AppTheme.Space.sm) {
                Text(title)
                    .font(AppTheme.Typography.title3)
                    .tracking(AppTheme.Tracking.title)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(titleID)
                Spacer(minLength: 0)
                CloseIconButton(accessibilityID: closeID, action: onClose)
                    .padding(.trailing, -AppTheme.Space.sm)
            }
            .padding(.vertical, AppTheme.Space.xs)

            HugsContentHeight {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                            content
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, AppTheme.Space.md)
                        .environment(\.trayReveal) { id in
                            proxy.scrollTo(id, anchor: .bottom)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                }
            }

            PrimaryButton(title: saveTitle, accessibilityID: saveID, action: onSave)
                .padding(.vertical, AppTheme.Space.xs)
        }
        .padding(.horizontal, AppTheme.Space.md)
    }
}

struct TrayBox<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, AppTheme.Space.md)
            .padding(.vertical, AppTheme.Space.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                AppTheme.Color.canvas,
                in: RoundedRectangle(cornerRadius: AppTheme.Layout.trayFieldRadius, style: .continuous)
            )
    }
}

/// Text field with its label inside the box. Tapping anywhere in the box starts editing.
struct TrayField: View {
    let title: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var usesMono = false
    /// More than one line turns the field into a growing text area.
    var lines: ClosedRange<Int> = 1...1
    var characterLimit: Int?
    /// Opens the keyboard as soon as the tray appears.
    var startsFocused = false
    var accessibilityID: String

    @FocusState private var isFocused: Bool
    @Environment(\.trayReveal) private var reveal

    var body: some View {
        TrayBox {
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                HStack {
                    Text(title)
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(AppTheme.Color.textSecondary)
                    if let characterLimit {
                        Spacer(minLength: 0)
                        Text("\(text.count)/\(characterLimit)")
                            .font(AppTheme.Typography.mono(size: 12, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.Color.textSecondary)
                            .accessibilityIdentifier("\(accessibilityID)-count")
                    }
                }
                field
                    .font(usesMono ? AppTheme.Typography.mono(size: 16, weight: .medium) : AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textPrimary)
                    .keyboardType(keyboard)
                    .focused($isFocused)
                    .accessibilityLabel(title)
                    .accessibilityIdentifier(accessibilityID)
            }
        }
        .contentShape(Rectangle())
        .id(accessibilityID)
        .onTapGesture { isFocused = true }
        .onAppear { if startsFocused { isFocused = true } }
        .onChange(of: isFocused) { _, focused in
            if focused { reveal(accessibilityID) }
        }
        .onChange(of: text) { _, newValue in
            if let characterLimit, newValue.count > characterLimit {
                text = String(newValue.prefix(characterLimit))
            }
            // A growing text area can outgrow the viewport while typing.
            if isFocused { reveal(accessibilityID) }
        }
    }

    @ViewBuilder
    private var field: some View {
        if lines.upperBound > 1 {
            TextField("", text: $text, axis: .vertical)
                .lineLimit(lines)
        } else {
            TextField("", text: $text)
        }
    }
}

struct TrayDateField: View {
    let title: String
    @Binding var date: Date
    var accessibilityID: String

    var body: some View {
        TrayBox {
            DatePicker(selection: $date, displayedComponents: .date) {
                Text(title)
                    .font(AppTheme.Typography.callout)
                    .foregroundStyle(AppTheme.Color.textSecondary)
            }
            .tint(AppTheme.Color.accent)
            .accessibilityIdentifier(accessibilityID)
        }
    }
}

struct TrayChip: View {
    let title: String
    var logo: String?
    var systemImage: String?
    let isSelected: Bool
    var accessibilityID: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: 6) {
                if let logo {
                    BrandLogoView(assetName: logo, size: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                if let systemImage {
                    Image(systemName: systemImage).accessibilityHidden(true)
                }
                Text(title)
            }
                .font(AppTheme.Typography.inter(size: 14, weight: .medium, relativeTo: .subheadline))
                .foregroundStyle(isSelected ? AppTheme.Color.matteChalkActiveInk : AppTheme.Color.matteChalkInactiveInk)
                .padding(.horizontal, AppTheme.Space.md)
                .frame(minHeight: AppTheme.Layout.trayChipHeight)
                .background(isSelected ? AppTheme.Color.matteChalkActiveFill : .clear, in: Capsule())
                .overlay {
                    // Without an outline, an unselected chip reads as a label.
                    Capsule().strokeBorder(AppTheme.Color.textPrimary.opacity(isSelected ? 0 : 0.22), lineWidth: 1)
                }
                .frame(minHeight: AppTheme.TapTarget.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(QuietButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier(accessibilityID)
    }
}

struct TrayChipRow<Chips: View>: View {
    let title: String
    @ViewBuilder var chips: Chips

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
            Text(title)
                .font(AppTheme.Typography.feedMeta)
                .foregroundStyle(AppTheme.Color.textSecondary)
            ScrollView(.horizontal) {
                HStack(spacing: AppTheme.Space.xs) { chips }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }
}

struct TrayBoxAndPapers: View {
    @Binding var hasBox: Bool
    @Binding var hasPapers: Bool
    var idPrefix: String

    var body: some View {
        TrayChipRow(title: "Comes with") {
            TrayChip(title: "Box", isSelected: hasBox, accessibilityID: "\(idPrefix)-box") { hasBox.toggle() }
            TrayChip(title: "Papers", isSelected: hasPapers, accessibilityID: "\(idPrefix)-papers") { hasPapers.toggle() }
        }
    }
}

struct TrayError: View {
    let message: String
    var accessibilityID: String

    var body: some View {
        Text(message)
            .font(AppTheme.Typography.feedMeta)
            .foregroundStyle(AppTheme.Color.negative)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(accessibilityID)
    }
}
