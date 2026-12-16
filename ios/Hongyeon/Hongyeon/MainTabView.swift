//
//  MainTabView.swift
//  Hongyeon
//

import SwiftUI

// Once paired: Home for the two of you, Compass for distance and direction.
struct MainTabView: View {
    @ObservedObject private var appState = AppState.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("Home", systemImage: "heart") {
                HomeView()
            }
            Tab("Compass", systemImage: "location.north.circle") {
                CompassView()
            }
        }
        .tint(Theme.accent)
        .overlay {
            if let nudge = appState.incomingNudge {
                HeartShower(nudge: nudge) {
                    appState.incomingNudge = nil
                }
                .id(nudge.id) // more hearts mid-jar keep the id, so they join it
            }
        }
        // Opening the app any way (a notification, the icon) shows the hearts sent while away.
        .task {
            await claimHearts()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await claimHearts() }
            }
        }
    }
}

#Preview {
    MainTabView()
}
