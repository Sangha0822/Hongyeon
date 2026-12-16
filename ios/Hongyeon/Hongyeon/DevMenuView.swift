//
//  DevMenuView.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 8/25/26.
//

import SwiftUI
import CoreLocation

// Test tools only. Compiled out of TestFlight and App Store builds (App Review 2.3.1
// rejects hidden features).
#if DEBUG
struct DevMenuView: View {
    @StateObject private var locationManager = LocationManager.shared
    @State private var freshnessLog: [String] = []
    @AppStorage(heartShowerCardKey) private var showerCard: HeartShowerCard = .classic
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Button("Show the Connected page again") {
                AppState.shared.justConnected = true
            }

            Picker("Heart shower card", selection: $showerCard) {
                Text("Classic").tag(HeartShowerCard.classic)
                Text("Postage stamp").tag(HeartShowerCard.stamp)
                Text("Thread heart").tag(HeartShowerCard.thread)
                Text("Taped note").tag(HeartShowerCard.note)
                Text("Heart jar").tag(HeartShowerCard.jar)
                Text("Thread charms").tag(HeartShowerCard.charms)
            }

            // Plays it as if my partner had just sent 7, once this menu has closed.
            Button("Play heart shower") {
                dismiss()
                Task {
                    try? await Task.sleep(for: .seconds(0.5))
                    AppState.shared.incomingNudge = IncomingNudge(count: 7, from: AppState.shared.partnerName ?? "Alex")
                }
            }

            Text("Location status: \(statusText)")

            Button("Request Location Permission") {
                locationManager.requestPermission()
            }
            Button("Upgrade to Always") {
                locationManager.requestAlwaysPermission()
            }
            Button("Save Test Token") {
                SessionStore.save("test-jwt-12345")
            }
            Button("Load Test Token") {
                print("Loaded: \(SessionStore.load() ?? "nothing found")")
            }
            Button("Clear Test Token") {
                SessionStore.clear()
            }
            Button("Get My Location") {
                locationManager.requestLocation()
            }
            Text(locationText)

            Button("Start Background Tracking") {
                locationManager.startSignificantLocationChanges()
            }
            
            Text(locationManager.postStatus)
            
            Button("Clear Freshness Log") {
                UserDefaults.standard.removeObject(forKey: "freshnessLog")
                freshnessLog = []
            }
            Button("Refresh Freshness Log (\(freshnessLog.count) entries)") {
                freshnessLog = UserDefaults.standard.stringArray(forKey: "freshnessLog") ?? []
            }

            List(freshnessLog, id: \.self) { entry in
                Text(entry)
                    .font(.caption)
            }
        }
        .onAppear {
            freshnessLog = UserDefaults.standard.stringArray(forKey: "freshnessLog") ?? []
        }
        .padding()
    }

    private var statusText: String {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            return "Not asked yet"
        case .authorizedWhenInUse:
            return "Granted (When In Use)"
        case .authorizedAlways:
            return "Granted (Always)"
        case .denied, .restricted:
            return "Denied"
        @unknown default:
            return "Unknown"
        }
    }

    
    private var locationText: String {
        guard let location = locationManager.lastLocation else {
            return "No location yet"
        }
        return "Lat: \(location.coordinate.latitude), Lng: \(location.coordinate.longitude)"
    }
}

#Preview {
    DevMenuView()
}
#endif
