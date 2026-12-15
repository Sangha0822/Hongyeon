//
//  LocationManager.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 8/25/26.
//

import Foundation
import CoreLocation
import Combine



private let askedForAlwaysKey = "askedForAlways"

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationManager()
    private let manager = CLLocationManager()
    @Published var authorizationStatus: CLAuthorizationStatus
    
    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }
    
    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }
    
    // True right after a "Don't Allow" in our own popup, so onboarding can answer it calmly.
    // Turning location off later in Settings doesn't set it; Home handles that case.
    @Published var justDenied = false

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let previous = authorizationStatus
        authorizationStatus = manager.authorizationStatus
        if previous == .notDetermined && authorizationStatus == .denied {
            justDenied = true
        } else if authorizationStatus != .denied {
            justDenied = false
        }
    }
    
    @Published var lastLocation: CLLocation?
    
    func requestLocation() {
        manager.requestLocation()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        lastLocation = location // still used on my own Compass while paused
        guard !AppState.shared.sharingPaused else { return }
        Task {
            postStatus = await postLocation(location)
        }
    }


    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }

    @Published var postStatus: String = ""

    // iOS shows its "Change to Always Allow" popup only once, and doesn't tell the app when the
    // person keeps "While Using", so the app remembers that it has used its one chance.
    @Published var askedForAlways = UserDefaults.standard.bool(forKey: askedForAlwaysKey)

    // Background updates need "Always"; with "While Using" they only arrive while the app is open.
    var needsAlwaysStep: Bool {
        authorizationStatus == .authorizedWhenInUse && !askedForAlways
    }

    // They kept "While Using" when asked for "Always". iOS won't ask again, so the app points to
    // Settings (a note on Home, a card on Compass) until Always is on.
    var keptWhileUsing: Bool {
        authorizationStatus == .authorizedWhenInUse && askedForAlways
    }

    func requestAlwaysPermission() {
        UserDefaults.standard.set(true, forKey: askedForAlwaysKey)
        askedForAlways = true
        manager.requestAlwaysAuthorization()
    }
    func startSignificantLocationChanges() {
        manager.startMonitoringSignificantLocationChanges()
    }

    // Pausing stops background updates; resuming restarts them and sends a fresh location right
    // away, so my partner's distance comes back with current data. Returns whether it worked.
    func setPaused(_ paused: Bool) async -> Bool {
        guard await setSharingPaused(paused) else { return false }
        AppState.shared.sharingPaused = paused
        if paused {
            manager.stopMonitoringSignificantLocationChanges()
        } else {
            manager.startMonitoringSignificantLocationChanges()
            manager.requestLocation()
        }
        return true
    }
    
}
