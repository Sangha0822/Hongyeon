//
//  LocationClient.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 9/18/26.
//

import Foundation
import CoreLocation

func postLocation(_ location: CLLocation) async -> String {
    guard let token = SessionStore.load() else {
        return "Not signed in"
    }

    let url = URL(string: "https://hongyeon-api.onrender.com/location")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

    let body: [String: Double] = [
        "lat": location.coordinate.latitude,
        "lng": location.coordinate.longitude
    ]
    request.httpBody = try? JSONSerialization.data(withJSONObject: body)

    do {
        let (_, response) = try await URLSession.shared.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
            return "Sent successfully!"
        } else {
            return "Server error"
        }
    } catch {
        return "Network error: \(error.localizedDescription)"
    }
}


struct PartnerLocationStatus {
    let lat: Double
    let lng: Double
    let updatedAt: Date?
}

// What the server says about the partner's location.
enum PartnerLocation {
    case shared(PartnerLocationStatus)
    case paused(since: Date?)
    case notSharedYet
}

// The server's timestamps: ISO 8601 with fractional seconds.
private func serverDate(_ value: Any?) -> Date? {
    guard let string = value as? String else { return nil }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.date(from: string)
}

// nil means the request failed, so the screen can keep what it already shows.
func fetchPartnerLocationStatus() async -> PartnerLocation? {
    guard let token = SessionStore.load() else { return nil }

    let url = URL(string: "https://hongyeon-api.onrender.com/location")!
    var request = URLRequest(url: url)
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

    do {
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        // The server says this account is no longer paired (the partner disconnected):
        // re-check /me so the app leaves Home.
        if json["paired"] as? Bool == false {
            await AppState.shared.refresh()
            return nil
        }
        if json["paused"] as? Bool == true {
            return .paused(since: serverDate(json["paused_at"]))
        }
        guard let lat = json["lat"] as? Double, let lng = json["lng"] as? Double else { return .notSharedYet }

        return .shared(PartnerLocationStatus(lat: lat, lng: lng, updatedAt: serverDate(json["updated_at"])))
    } catch {
        print("Failed to fetch partner location status: \(error.localizedDescription)")
        return nil
    }
}


// Pauses or resumes sharing my location. Returns whether the server accepted it.
func setSharingPaused(_ paused: Bool) async -> Bool {
    guard let token = SessionStore.load() else { return false }

    let url = URL(string: "https://hongyeon-api.onrender.com/me/sharing")!
    var request = URLRequest(url: url)
    request.httpMethod = "PUT"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    request.httpBody = try? JSONSerialization.data(withJSONObject: ["paused": paused])

    do {
        let (_, response) = try await URLSession.shared.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode == 200
    } catch {
        print("Pause sharing failed: \(error.localizedDescription)")
        return false
    }
}

func fetchPartnerLocation(receivedAt: Date) async {
    let displayFormatter = DateFormatter()
    displayFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    displayFormatter.timeZone = TimeZone(identifier: "Asia/Seoul")
    let koreaTime = displayFormatter.string(from: receivedAt)

    guard let token = SessionStore.load() else {
        logFreshnessEntry("FAILURE at \(koreaTime) KST: not signed in")
        return
    }

    guard let url = URL(string: "https://hongyeon-api.onrender.com/location") else { return }
    var request = URLRequest(url: url)
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

    do {
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        print("Fetched partner location: \(json)")

        if let updatedAtString = json["updated_at"] as? String {
            let isoFormatter = ISO8601DateFormatter()
            isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let updatedAt = isoFormatter.date(from: updatedAtString) {
                let elapsed = receivedAt.timeIntervalSince(updatedAt)
                print("Time elapsed since the location was posted: \(elapsed) seconds")
                logFreshnessEntry("SUCCESS at \(koreaTime) KST: \(String(format: "%.2f", elapsed))s elapsed")
            }
        }
    } catch {
        print("Failed to fetch partner location: \(error.localizedDescription)")
        logFreshnessEntry("FAILURE at \(koreaTime) KST: \(error.localizedDescription)")
    }
}

// Only the dev menu reads this log, and it grows forever, so release builds keep none.
func logFreshnessEntry(_ entry: String) {
    #if DEBUG
    var log = UserDefaults.standard.stringArray(forKey: "freshnessLog") ?? []
    log.append(entry)
    UserDefaults.standard.set(log, forKey: "freshnessLog")
    #endif
}
