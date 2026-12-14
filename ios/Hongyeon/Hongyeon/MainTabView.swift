//
//  MainTabView.swift
//  Hongyeon
//

import SwiftUI

// Once paired: Home for the two of you, Compass for distance and direction.
struct MainTabView: View {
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
    }
}

#Preview {
    MainTabView()
}
