//
//  EnterCodeView.swift
//  Hongyeon
//

import SwiftUI

// "I have a code": the joiner types their partner's invitation code and connects.
struct EnterCodeView: View {
    @AppStorage(DesignTrial.enterCodeKey) private var trial = "E2"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entered = "" // only the six code characters; "HY-" is shown, never typed
    @State private var isJoining = false
    @State private var errorMessage: String?
    @State private var shakes: CGFloat = 0
    @State private var failures = 0
    @FocusState private var isFieldFocused: Bool

    private var canJoin: Bool {
        entered.count == 6 && !isJoining
    }

    // Keeps only what a code can contain. A pasted "HY-K7MQ2X" or "k7 mq2x" becomes "K7MQ2X".
    private func cleaned(_ text: String) -> String {
        var code = text.uppercased()
        if code.hasPrefix("HY-") {
            code.removeFirst(3)
        }
        return String(code.filter { $0.isLetter || $0.isNumber }.prefix(6))
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    OnboardingProgress(step: 3)
                        .frame(maxWidth: .infinity) // centred even on left-aligned pages
                        .padding(.bottom, 8)

                    if trial == "E3" {
                        messageHint
                            .padding(.bottom, 4)
                    }

                    Text("Find your\nother end")
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)

                    Text("Enter the code your partner sent you.")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)

                    Group {
                        if trial == "E3" {
                            codeField
                        } else {
                            codeBoxes
                        }
                    }
                    .padding(.top, 16)
                    .modifier(ShakeEffect(shakes: shakes))
                    .sensoryFeedback(.error, trigger: failures)
                    .onChange(of: entered) { _, newValue in
                        errorMessage = nil // typing again clears the last error
                        let code = cleaned(newValue)
                        if code != newValue {
                            entered = code
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.accent)
                    }

                    HStack {
                        if trial != "E3" {
                            PasteButton(payloadType: String.self) { strings in
                                Task { @MainActor in
                                    entered = cleaned(strings.first ?? "")
                                }
                            }
                            .tint(Theme.accent)
                            .buttonBorderShape(.capsule)
                            .labelStyle(.titleAndIcon)
                        }

                        Spacer()

                        Button(action: join) {
                            HStack(spacing: 8) {
                                Text(isJoining ? "Connecting…" : "Connect")
                                if !isJoining {
                                    Image(systemName: "arrow.right")
                                }
                            }
                        }
                        .buttonStyle(PillButtonStyle())
                        .disabled(!canJoin)
                    }
                    .padding(.top, 8)

                    Label("A private space. Only for two.", systemImage: "lock")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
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
        // Opens the keyboard once the slide-in has finished (focusing mid-animation
        // leaves the page behind the keyboard).
        .task {
            try? await Task.sleep(for: .milliseconds(500))
            isFieldFocused = true
        }
    }

    // E2: one box per character. The real text field sits on top with clear text, so typing,
    // pasting and deleting work as usual while the boxes show what's typed.
    private var codeBoxes: some View {
        ZStack {
            CodeTiles(code: entered,
                      activeIndex: isFieldFocused && entered.count < 6 ? entered.count : nil,
                      isError: errorMessage != nil)

            textField
                .foregroundStyle(.clear)
                .tint(.clear) // the boxes draw their own caret
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity)
    }

    // E3: one large field with "HY-" in front.
    private var codeField: some View {
        HStack(spacing: 0) {
            Text("HY-")
                .foregroundColor(Theme.textSecondary)
            textField
                .foregroundColor(Theme.textPrimary)
                .tint(Theme.accent)
        }
        .font(.system(size: 24, weight: .medium))
        .tracking(4)
        .padding(.vertical, 16)
        .padding(.horizontal, 18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(errorMessage == nil ? Theme.line : Theme.accent, lineWidth: 1)
        )
        // Tapping anywhere in the box, including on "HY-", puts the cursor in the field.
        .contentShape(Rectangle())
        .onTapGesture {
            isFieldFocused = true
        }
    }

    private var textField: some View {
        TextField("", text: $entered)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .keyboardType(.asciiCapable)
            .submitLabel(.join)
            .onSubmit(join)
            .focused($isFieldFocused)
            .accessibilityLabel("Your partner’s invitation code")
    }

    // E3: a picture of the invitation message, with an arrow pointing at the code.
    private var messageHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Their message looks like this")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)

            Text("Join me on Hongyeon. My invitation code is \(Text("HY-K7MQ2X").bold().foregroundStyle(Theme.accent).underline()).")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textPrimary)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(Theme.line.opacity(0.6), in: UnevenRoundedRectangle(
                    topLeadingRadius: 14, bottomLeadingRadius: 4, bottomTrailingRadius: 14, topTrailingRadius: 14))
                .padding(.trailing, 40)

            HStack {
                Spacer()
                Text("this part")
                    .font(Theme.handwrittenFont)
                    .foregroundColor(Theme.accent)
                Image(systemName: "arrow.turn.left.up")
                    .foregroundColor(Theme.accent)
            }
            .padding(.trailing, 48)
        }
        .accessibilityElement(children: .combine)
    }

    private func join() {
        guard canJoin else { return }
        isJoining = true
        errorMessage = nil

        Task {
            let result = await joinPairingCode(entered)
            // On success AppState is now "paired" and RootView moves on by itself.
            if case .failed(let errorCode) = result {
                errorMessage = message(for: errorCode)
                failures += 1
                withAnimation(reduceMotion ? nil : .linear(duration: 0.45)) {
                    shakes += 1
                }
                if errorCode == "already_paired" {
                    await AppState.shared.refresh()
                }
            }
            isJoining = false
        }
    }

    // The server's fixed error codes, turned into words for people.
    private func message(for errorCode: String?) -> String {
        switch errorCode {
        case "code_not_found":
            return "That code doesn’t work. It may have expired, so ask your partner for a new one."
        case "own_code":
            return "That’s your own code. Send it to your partner instead."
        case "partner_already_paired":
            return "Whoever made this code is already connected with someone else."
        case "already_paired":
            return "You’re already connected."
        case nil:
            return "Couldn’t reach Hongyeon. Check your connection and try again."
        default:
            return "Something went wrong. Please try again."
        }
    }
}

#Preview("E2") {
    NavigationStack {
        EnterCodeView()
    }
}
