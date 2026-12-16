//
//  Nudge.swift
//  Hongyeon
//

import Foundation
import UserNotifications
import Combine

// One request for a whole combo of taps; the server turns it into one notification for my partner.
func sendNudge(count: Int) async -> Bool {
    guard let token = SessionStore.load() else { return false }


    let url = URL(string: "https://hongyeon-api.onrender.com/nudge")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    request.httpBody = try? JSONSerialization.data(withJSONObject: ["count": count])

    do {
        let (_, response) = try await URLSession.shared.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode == 200
    } catch {
        print("Nudge failed: \(error.localizedDescription)")
        return false
    }
}

// Collects the hearts my partner sent since I last looked (the server adds them up and resets
// them), and shows them as one heart jar.
func claimHearts() async {
    guard let token = SessionStore.load() else { return }

    let url = URL(string: "https://hongyeon-api.onrender.com/nudge/claim")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

    do {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let count = json["count"] as? Int, count > 0,
              let from = json["from"] as? String else { return }
        AppState.shared.showHearts(count, from: from)
    } catch {
        print("Claiming hearts failed: \(error.localizedDescription)")
    }
}

// Whether my partner's nudges can show up on this phone. nil until we've checked.
final class NotificationPermission: ObservableObject {
    static let shared = NotificationPermission()
    @Published var status: UNAuthorizationStatus?

    func refresh() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func request() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refresh()
    }
}
