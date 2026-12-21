//
//  MainTabView.swift
//  Hongyeon
//

import SwiftUI

// Once paired: Home for the two of you, Plans for what's ahead, Compass for distance and direction.
private enum MainTab {
    case home, plans, compass
}

struct MainTabView: View {
    @ObservedObject private var appState = AppState.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = MainTab.home

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Home", systemImage: "heart", value: MainTab.home) {
                HomeView(openPlans: { selectedTab = .plans })
            }
            // Hearts that arrive on another tab wait for Home; the badge says how many.
            .badge(selectedTab == .home ? 0 : appState.incomingNudge?.count ?? 0)
            Tab("Plans", systemImage: "calendar", value: MainTab.plans) {
                PlansView()
            }
            Tab("Compass", systemImage: "location.north.circle", value: MainTab.compass) {
                CompassView()
            }
        }
        .tint(Theme.accent)
        .overlay {
            if selectedTab == .home, let nudge = appState.incomingNudge {
                HeartShower(nudge: nudge) {
                    appState.incomingNudge = nil
                }
                .id(nudge.id) // more hearts mid-jar keep the id, so they join it
            }
        }
        // Leaving Home mid-jar counts as seen: nobody has to sit through it to dismiss it.
        .onChange(of: selectedTab) { oldTab, _ in
            if oldTab == .home {
                appState.incomingNudge = nil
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
