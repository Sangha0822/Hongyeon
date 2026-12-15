//
//  MainTabView.swift
//  Hongyeon
//

import SwiftUI

// Once paired: Home for the two of you, Compass for distance and direction.
struct MainTabView: View {
    @ObservedObject private var appState = AppState.shared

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
                .id(nudge.id) // a new nudge mid-shower starts a fresh one
            }
        }
    }
}

#Preview {
    MainTabView()
}
