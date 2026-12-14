//
//  PartnerChoiceView.swift
//  Hongyeon
//

import SwiftUI

// The first screen for a signed-in user who isn't paired: invite a partner, or enter their code.
struct PartnerChoiceView: View {
    @ObservedObject private var appState = AppState.shared
    @State private var goToInvite = false
    @State private var checkedForCode = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 12) {
                        OnboardingProgress(step: 3)

                        // Full screen width, so each end runs off its edge.
                        RopeThreadArt()
                            .padding(.vertical, 8)

                        VStack(spacing: 12) {
                            if appState.partnerDisconnected {
                                Text("Your partner disconnected. You can connect again anytime.")
                                    .font(Theme.captionFont)
                                    .foregroundColor(Theme.textPrimary)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)
                                    .frame(maxWidth: .infinity)
                                    .background(Theme.blossom.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                                    .padding(.bottom, 8)
                            }

                            Text("Let’s connect our\nred thread.")
                                .font(Theme.displayFont)
                                .foregroundColor(Theme.textPrimary)

                            Text("Every thread has two ends.")
                                .font(Theme.bodyFont)
                                .foregroundColor(Theme.textSecondary)

                            VStack(spacing: 10) {
                                NavigationLink {
                                    InviteView()
                                } label: {
                                    choiceCard(symbol: "heart", title: "Invite your partner",
                                               detail: "Send a private code", isPrimary: true)
                                }

                                NavigationLink {
                                    EnterCodeView()
                                } label: {
                                    choiceCard(symbol: "number", title: "I have a code",
                                               detail: "Enter the one they sent you", isPrimary: false)
                                }
                            }
                            .buttonStyle(ChoiceCardButtonStyle())
                            .padding(.top, 20)
                        }
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    }
                    .padding(.top, 8)
                }

                Label("A private space. Only for two.", systemImage: "lock")
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)
                    .padding(.horizontal, 32)

                // Pairing is required and nothing sits behind this screen, so this is the
                // only way out for someone who signed in with the wrong account.
                HStack(spacing: 24) {
                    Button("Sign out") {
                        Task { await signOut() }
                    }
                    DeleteAccountButton()
                }
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)
                .underline()
                .frame(minHeight: 44)
                .padding(.bottom, 4)
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavWordmark()
            }
        }
        // The first screen in a stack gets room for a large title by default;
        // inline keeps the content right under the wordmark.
        .navigationBarTitleDisplayMode(.inline)
        // Swiping back from the code screen while its keyboard is still up would otherwise
        // squeeze this screen above the keyboard, then slide it down.
        .ignoresSafeArea(.keyboard)
        .navigationDestination(isPresented: $goToInvite) {
            InviteView()
        }
        // Reopening the app with a code still waiting goes straight back to the invite screen.
        .task {
            guard !checkedForCode else { return }
            checkedForCode = true
            if (try? await fetchPairingCode()) != nil {
                goToInvite = true
            }
        }
    }

    // A large tappable card: a symbol in a circle, a title, a line of detail, and a chevron.
    private func choiceCard(symbol: String, title: String, detail: String, isPrimary: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundColor(isPrimary ? .white : Theme.threadDeep)
                .frame(width: 44, height: 44)
                .background(isPrimary ? Color.white.opacity(0.16) : Theme.blossom, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.bodyFont.weight(.semibold))
                Text(detail)
                    .font(Theme.captionFont)
                    .foregroundColor(isPrimary ? .white.opacity(0.85) : Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .opacity(0.7)
        }
        .foregroundColor(isPrimary ? .white : Theme.textPrimary)
        .padding(16)
        .background(isPrimary ? Theme.accent : Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            if !isPrimary {
                RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1)
            }
        }
        // Red surfaces cast a soft red shadow, never a grey one.
        .shadow(color: isPrimary ? Theme.threadDeep.opacity(0.28) : .clear, radius: 11, y: 10)
    }
}

private struct ChoiceCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

#Preview {
    NavigationStack {
        PartnerChoiceView()
    }
}
