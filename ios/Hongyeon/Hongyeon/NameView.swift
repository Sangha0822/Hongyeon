//
//  NameView.swift
//  Hongyeon
//

import SwiftUI

// Asks for the user's name. New users see it before sign-in; a signed-in account
// that still has no name sees it again (isMissingName) before pairing.
struct NameView: View {
    var isMissingName = false

    // Saved on the phone, not in the view: signing in replaces this whole screen stack,
    // and the name has to survive until AppState saves it to the account.
    @AppStorage(draftNameKey) private var draftName = ""
    @State private var name = "" // what's being typed; saved to draftName on Next
    @State private var goToAnniversary = false
    @State private var isSaving = false
    @State private var showsError = false
    @FocusState private var isNameFocused: Bool
    @State private var lineDrawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !isMissingName {
                        OnboardingProgress(step: 1)
                            .frame(maxWidth: .infinity) // centred even on left-aligned pages
                            .padding(.bottom, 8)
                    }

                    Text("What should we\ncall you?")
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)

                    Text(isMissingName ? "Your account doesn’t have a name yet." : "Just the name your person calls you.")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)

                    signatureField
                        .padding(.top, 28)

                    if showsError {
                        Text("Couldn’t save your name. Please try again.")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.accent)
                    }

                    HStack {
                        Spacer()
                        Button(action: continueToNextStep) {
                            HStack(spacing: 8) {
                                Text("Next")
                                Image(systemName: "arrow.right")
                            }
                        }
                        .buttonStyle(PillButtonStyle())
                        .disabled(trimmedName.isEmpty || isSaving)
                    }
                    .padding(.top, 12)
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavWordmark()
            }
        }
        // The first screen in a stack gets room for a large title by default;
        // inline keeps the content right under the wordmark.
        .navigationBarTitleDisplayMode(.inline)
        // Opens the keyboard on arrival, and again when coming back from the next screen.
        // Waits for the slide-in to finish: focusing mid-animation opens the keyboard,
        // but SwiftUI misses the safe-area change and the page doesn't move up.
        .task {
            if name.isEmpty {
                name = draftName // a name saved on an earlier visit
            }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.8)) {
                lineDrawn = true
            }
            try? await Task.sleep(for: .milliseconds(500))
            isNameFocused = true
        }
        .navigationDestination(isPresented: $goToAnniversary) {
            AnniversaryView()
        }
    }

    // The name written large in Caveat on a red line, as if signed. The real text field sits
    // underneath with clear text, so typing, the caret and editing work as usual, while
    // the visible copy inks in each new letter.
    private var signatureField: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .leading) {
                if name.isEmpty {
                    Text("Your name")
                        .foregroundColor(Theme.textSecondary.opacity(0.5))
                } else {
                    Text(name)
                        .foregroundColor(Theme.textPrimary)
                        .textRenderer(InkReveal(revealed: Double(name.count)))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: name.count)
                }

                TextField("", text: $name)
                    .foregroundStyle(.clear)
                    .tint(Theme.accent) // red caret
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.continue)
                    .onSubmit(continueToNextStep)
                    .focused($isNameFocused)
                    .accessibilityLabel("Your name")
                    // The server accepts at most 20 characters.
                    .onChange(of: name) { _, newValue in
                        if newValue.count > 20 {
                            name = String(newValue.prefix(20))
                        }
                    }
            }
            .font(Theme.nameEntryFont)
            .lineLimit(1)
            // Past this size a long name would scroll inside the field and drift from its copy.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            Rectangle()
                .fill(Theme.accent)
                .frame(height: 1.5)
                .scaleEffect(x: lineDrawn ? 1 : 0, anchor: .leading)
                .accessibilityHidden(true)
        }
    }

    // Shared by the Next button and the keyboard's return key.
    private func continueToNextStep() {
        guard !trimmedName.isEmpty, !isSaving else { return }

        guard isMissingName else {
            draftName = trimmedName
            goToAnniversary = true
            return
        }

        // Already signed in: save straight to the account, then let AppState move on.
        isSaving = true
        showsError = false
        Task {
            if await saveName(trimmedName) {
                await AppState.shared.refresh()
            } else {
                showsError = true
            }
            isSaving = false
        }
    }
}

// Draws the first `revealed` letters in full and fades in the next one, so a new letter
// inks in as it's typed. Animating `revealed` from n to n + 1 animates just that letter.
private struct InkReveal: TextRenderer, Animatable {
    var revealed: Double

    var animatableData: Double {
        get { revealed }
        set { revealed = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        var index = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    var letter = context
                    letter.opacity = min(1, max(0, revealed - Double(index)))
                    letter.draw(glyph)
                    index += 1
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        NameView()
    }
}

#Preview("Large text") {
    NavigationStack {
        NameView()
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
