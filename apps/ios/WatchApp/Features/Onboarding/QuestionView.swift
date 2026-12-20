import SwiftUI

struct QuestionView: View {
    let title: String
    let subtitle: String
    let options: [String]
    let selection: String?
    var onSelect: (String) -> Void
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.lg) {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                Text(title)
                    .font(Tokens.Typography.title)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("question-title")
                Text(subtitle)
                    .font(Tokens.Typography.body)
                    .foregroundStyle(Tokens.Color.textSecondary)
            }

            VStack(spacing: Tokens.Space.sm) {
                ForEach(options, id: \.self) { option in
                    Button {
                        Haptics.selection()
                        onSelect(option)
                    } label: {
                        HStack {
                            Text(option)
                                .font(Tokens.Typography.body)
                                .foregroundStyle(Tokens.Color.textPrimary)
                            Spacer()
                            if selection == option {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Tokens.Color.accent)
                            }
                        }
                        .padding(.horizontal, Tokens.Space.md)
                        .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                        .background(Tokens.Color.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                                .stroke(
                                    selection == option ? Tokens.Color.accent : Tokens.Color.stroke,
                                    lineWidth: Tokens.Stroke.hairline
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("option-\(option)")
                }
            }

            Spacer()
            PrimaryButton(
                title: "Continue",
                accessibilityID: "question-continue",
                isEnabled: selection != nil,
                action: onContinue
            )
        }
        .padding(Tokens.Space.lg)
    }
}

struct MakersQuestionView: View {
    @Binding var selection: Set<String>
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.lg) {
            VStack(alignment: .leading, spacing: Tokens.Space.sm) {
                Text("What makers are your favorite?")
                    .font(Tokens.Typography.title)
                    .foregroundStyle(Tokens.Color.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("question-title")
                Text("Choose as many as you like.")
                    .font(Tokens.Typography.body)
                    .foregroundStyle(Tokens.Color.textSecondary)
            }

            FlexibleMakerGrid(selection: $selection)

            Spacer()
            PrimaryButton(
                title: "Continue",
                accessibilityID: "question-continue",
                isEnabled: !selection.isEmpty,
                action: onContinue
            )
        }
        .padding(Tokens.Space.lg)
    }
}

private struct FlexibleMakerGrid: View {
    @Binding var selection: Set<String>

    var body: some View {
        VStack(spacing: Tokens.Space.sm) {
            ForEach(OnboardingAnswers.makers, id: \.self) { maker in
                Button {
                    Haptics.selection()
                    if selection.contains(maker) {
                        selection.remove(maker)
                    } else {
                        selection.insert(maker)
                    }
                } label: {
                    HStack {
                        Text(maker)
                            .font(Tokens.Typography.body)
                            .foregroundStyle(Tokens.Color.textPrimary)
                        Spacer()
                        if selection.contains(maker) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Tokens.Color.accent)
                        }
                    }
                    .padding(.horizontal, Tokens.Space.md)
                    .frame(maxWidth: .infinity, minHeight: Tokens.TapTarget.minimum)
                    .background(Tokens.Color.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: Tokens.Radius.sm, style: .continuous)
                            .stroke(
                                selection.contains(maker) ? Tokens.Color.accent : Tokens.Color.stroke,
                                lineWidth: Tokens.Stroke.hairline
                            )
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("maker-\(maker)")
            }
        }
    }
}
