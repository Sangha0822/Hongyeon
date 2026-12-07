//
//  AccountSheet.swift
//  Hongyeon
//

import SwiftUI

let privacyPolicyURL = URL(string: "https://sangha0822.github.io/Hongyeon/privacy/")!

// Opened from the gear on Home. Each action changes the account status, which swaps
// Home out and closes this sheet with it.
struct AccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var appState = AppState.shared
    @State private var confirmsDisconnect = false
    @State private var isDisconnecting = false
    @State private var showsDisconnectError = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(isDisconnecting ? "Disconnecting..." : "Disconnect from \(partnerName)") {
                        confirmsDisconnect = true
                    }
                    .disabled(isDisconnecting)

                    Button("Sign out") {
                        Task { await signOut() }
                    }
                }
                .foregroundColor(Theme.textPrimary)
                .listRowBackground(Theme.cardBackground)

                Section {
                    DeleteAccountButton()
                        .foregroundColor(.red)
                } footer: {
                    Text("Removes your account and everything stored about it.")
                        .foregroundColor(Theme.textSecondary)
                }
                .listRowBackground(Theme.cardBackground)

                Section {
                    Link("Privacy Policy", destination: privacyPolicyURL)
                        .foregroundColor(Theme.textPrimary)
                }
                .listRowBackground(Theme.cardBackground)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundColor(Theme.textPrimary)
                }
            }
            .confirmationDialog("Disconnect from \(partnerName)?", isPresented: $confirmsDisconnect, titleVisibility: .visible) {
                Button("Disconnect", role: .destructive, action: disconnect)
            } message: {
                Text("You’ll both go back to the connect screen, and your shared date is cleared.")
            }
            .alert("Couldn’t disconnect", isPresented: $showsDisconnectError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Check your connection and try again.")
            }
        }
    }

    private var partnerName: String {
        appState.partnerName ?? "your partner"
    }

    private func disconnect() {
        isDisconnecting = true
        Task {
            showsDisconnectError = !(await unpairPartner())
            isDisconnecting = false
        }
    }
}

#Preview {
    AccountSheet()
}
