//
//  Nudge.swift
//  Hongyeon
//

import Foundation
import UserNotifications
import Combine

let nudgeStyleKey = "nudgeStyle" // dev menu: which wording the server uses

// One request for a whole combo of taps; the server turns it into one notification for my partner.
func sendNudge(count: Int) async -> Bool {
    guard let token = SessionStore.load() else { return false }

    var body: [String: Any] = ["count": count]
    #if DEBUG
    if let style = UserDefaults.standard.string(forKey: nudgeStyleKey) {
        body["style"] = style
    }
    #endif

    let url = URL(string: "https://hongyeon-api.onrender.com/nudge")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    request.httpBody = try? JSONSerialization.data(withJSONObject: body)

    do {
        let (_, response) = try await URLSession.shared.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode == 200
    } catch {
        print("Nudge failed: \(error.localizedDescription)")
        return false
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
