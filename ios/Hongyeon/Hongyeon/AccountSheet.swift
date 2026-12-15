//
//  AccountSheet.swift
//  Hongyeon
//

import SwiftUI

let privacyPolicyURL = URL(string: "https://sangha0822.github.io/Hongyeon/privacy/")!

// Opened from the gear on Home: the two of us first, then everyday settings, then the two
// serious actions, each saying what happens. Signing out, disconnecting or deleting changes the
// account status, which swaps Home out and closes this sheet with it.
struct AccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var appState = AppState.shared
    @State private var confirmsDisconnect = false
    @State private var isDisconnecting = false
    @State private var showsDisconnectError = false
    @State private var showsAnniversarySheet = false
    @ObservedObject private var locationManager = LocationManager.shared

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Account")
                            .font(Theme.taglineFont)
                            .foregroundColor(Theme.textPrimary)
                        Spacer()
                        Button("Done") { dismiss() }
                            .font(Theme.bodyFont.weight(.semibold))
                            .foregroundColor(Theme.accent)
                            .frame(minHeight: 44)
                    }

                    coupleCard

                    VStack(spacing: 0) {
                        Button {
                            showsAnniversarySheet = true
                        } label: {
                            row(icon: "calendar", title: "Anniversary", value: anniversaryText)
                        }
                        Divider().overlay(Theme.line)
                        HStack(spacing: 12) {
                            Image(systemName: "location")
                                .foregroundColor(Theme.textSecondary)
                                .frame(width: 22)
                                .accessibilityHidden(true)
                            Toggle("Share my location", isOn: Binding(
                                get: { !appState.sharingPaused },
                                set: { sharing in Task { _ = await locationManager.setPaused(!sharing) } }
                            ))
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textPrimary)
                            .tint(Theme.accent)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        Divider().overlay(Theme.line)
                        Link(destination: privacyPolicyURL) {
                            row(icon: "lock", title: "Privacy Policy", value: nil)
                        }
                        Divider().overlay(Theme.line)
                        Button {
                            Task { await signOut() }
                        } label: {
                            row(icon: "rectangle.portrait.and.arrow.right", title: "Sign out", value: nil, showsChevron: false)
                        }
                    }
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))

                    VStack(alignment: .leading, spacing: 4) {
                        Button(isDisconnecting ? "Disconnecting…" : "Disconnect from \(partnerName)") {
                            confirmsDisconnect = true
                        }
                        .font(Theme.bodyFont.weight(.semibold))
                        .foregroundColor(Theme.accent)
                        .disabled(isDisconnecting)
                        .frame(minHeight: 44)
                        Text("You’ll both go back to the connect screen, and your shared date is cleared.")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.textSecondary)
                    }
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 4) {
                        DeleteAccountButton()
                            .font(Theme.bodyFont.weight(.semibold))
                            .foregroundColor(Theme.accent)
                            .frame(minHeight: 44)
                        Text("Removes your account and everything stored about it.")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
        }
        .sheet(isPresented: $showsAnniversarySheet) {
            AnniversarySheet()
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

    // Our initials joined by the thread, our names, and how long we've been together.
    private var coupleCard: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                initialCircle(appState.displayName)
                CoupleThread()
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    .frame(width: 56, height: 24)
                    .accessibilityHidden(true)
                initialCircle(appState.partnerName)
            }

            Text("\(appState.displayName ?? "You") & \(partnerName)")
                .font(Theme.namesFont)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(togetherText)
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func initialCircle(_ name: String?) -> some View {
        Text(name?.first.map { String($0).uppercased() } ?? "♡")
            .font(Theme.namesFont)
            .foregroundColor(Theme.threadDeep)
            .frame(width: 46, height: 46)
            .background(Theme.blossom, in: Circle())
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func row(icon: String, title: String, value: String?, showsChevron: Bool = true) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(Theme.textSecondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textPrimary)
            Spacer()
            if let value {
                Text(value)
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textSecondary)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }

    private var anniversaryText: String {
        guard let anniversary = appState.anniversary, let date = anniversaryFormatter.date(from: anniversary) else {
            return "Add"
        }
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    private var togetherText: String {
        guard let anniversary = appState.anniversary,
              let date = anniversaryFormatter.date(from: anniversary),
              let day = dayNumber(since: anniversary, today: Date()) else {
            return "Connected"
        }
        return "Together since \(date.formatted(.dateTime.month(.abbreviated).day().year())) · Day \(day)"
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

// The short loose thread between our initials on the couple card.
private struct CoupleThread: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addCurve(to: CGPoint(x: rect.maxX, y: rect.midY),
                      control1: CGPoint(x: rect.minX + rect.width * 0.35, y: rect.minY),
                      control2: CGPoint(x: rect.minX + rect.width * 0.65, y: rect.maxY))
        return path
    }
}

#Preview {
    AccountSheet()
}
