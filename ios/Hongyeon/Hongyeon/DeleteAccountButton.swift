//
//  DeleteAccountButton.swift
//  Hongyeon
//

import SwiftUI

// Used on Home's account sheet and on the choice screen, so both ask the same question.
// The caller styles the label.
struct DeleteAccountButton: View {
    @ObservedObject private var appState = AppState.shared
    @State private var confirms = false
    @State private var isDeleting = false
    @State private var showsError = false

    var body: some View {
        Button(isDeleting ? "Deleting..." : "Delete account") {
            confirms = true
        }
        .disabled(isDeleting)
        .alert("Delete your account?", isPresented: $confirms) {
            Button("Delete Account", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(appState.status == .paired
                 ? "This permanently deletes your account and disconnects you from \(appState.partnerName ?? "your partner"). It can’t be undone."
                 : "This permanently deletes your account. It can’t be undone.")
        }
        .alert("Couldn’t delete your account", isPresented: $showsError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func delete() {
        isDeleting = true
        Task {
            // On success the app is signed out and this screen goes away on its own.
            showsError = !(await deleteAccount())
            isDeleting = false
        }
    }
}
