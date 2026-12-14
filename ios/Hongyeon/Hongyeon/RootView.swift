//
//  RootView.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 9/11/26.
//

import SwiftUI
import CoreLocation

struct RootView: View {
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var appState = AppState.shared
    @Environment(\.scenePhase) private var scenePhase
    // The first launch after install waits for the heart to finish drawing; later ones don't wait.
    @AppStorage("hasSeenLaunchAnimation") private var hasSeenLaunchAnimation = false
    @State private var isFirstLaunch = !UserDefaults.standard.bool(forKey: "hasSeenLaunchAnimation")
    @State private var holdsLaunch = !UserDefaults.standard.bool(forKey: "hasSeenLaunchAnimation")
    #if DEBUG
    @State private var devMenuTapCount = 0
    @State private var showDevMenu = false
    #endif

    var body: some View {
        ZStack {
            Group {
                switch holdsLaunch ? .checking : appState.status {
                case .checking, .unreachable:
                    LaunchView(isUnreachable: appState.status == .unreachable, drawsIn: isFirstLaunch)
                case .signedOut:
                    NavigationStack {
                        WelcomeView()
                    }
                    .tint(Theme.textPrimary) // ink back chevrons; red stays for actions
                case .needsName:
                    NavigationStack {
                        NameView(isMissingName: true)
                    }
                case .unpaired:
                    NavigationStack {
                        PartnerChoiceView()
                    }
                    .tint(Theme.textPrimary)
                case .paired:
                    if appState.justConnected {
                        NavigationStack {
                            ConnectedView()
                        }
                    } else if locationManager.authorizationStatus == .notDetermined || locationManager.justDenied {
                        NavigationStack {
                            LocationOnboardingView()
                        }
                    } else if locationManager.needsAlwaysStep {
                        NavigationStack {
                            AlwaysLocationView()
                        }
                    } else {
                        MainTabView()
                    }
                }
            }
            // Screens fade into each other instead of cutting when the account status changes.
            .animation(.easeInOut(duration: 0.3), value: appState.status)
            .animation(.easeInOut(duration: 0.3), value: holdsLaunch)

            #if DEBUG
            // Top centre, over the wordmark, so it never covers a back button or Home's gear.
            VStack {
                Color.clear
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        devMenuTapCount += 1
                        if devMenuTapCount >= 5 {
                            devMenuTapCount = 0
                            showDevMenu = true
                        }
                    }
                Spacer()
            }
            #endif
        }
        .task {
            await AppState.shared.refresh()
        }
        .task {
            guard holdsLaunch else { return }
            try? await Task.sleep(for: .seconds(1.8)) // the heart's 1.6s draw-in, then a beat
            hasSeenLaunchAnimation = true
            holdsLaunch = false
        }
        // Coming back to the app re-checks the account, so a change made while it was in the
        // background (like the partner disconnecting) shows even if no push arrived.
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await AppState.shared.refresh() }
            }
        }
        #if DEBUG
        .sheet(isPresented: $showDevMenu) {
            DevMenuView()
        }
        #endif
    }
}
