//
//  AuthClient.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 9/9/26.
//

import Foundation

// Returns whether the app ended up signed in, so the screen can show a message when it didn't.
// Apple also sends a one-time authorization code; the server trades it for a token it can
// revoke if the account is ever deleted.
func signIn(endpoint: String, identityToken: String, authorizationCode: String? = nil) async -> Bool {
    let url = URL(string: "https://hongyeon-api.onrender.com/\(endpoint)")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    var body = ["identity_token": identityToken]
    if let authorizationCode {
        body["authorization_code"] = authorizationCode
    }
    request.httpBody = try? JSONSerialization.data(withJSONObject: body)

    do {
        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let token = json?["token"] as? String {
            SessionStore.save(token)
            registerDeviceTokenIfReady()
            await AppState.shared.refresh()
            return AppState.shared.status != .signedOut
        }
    } catch {
        print("Sign-in request failed: \(error.localizedDescription)")
    }
    return false
}

func signOut() async {
    // While the session still exists, so the server knows whose token it is.
    await unregisterDeviceToken()
    SessionStore.clear()
    await AppState.shared.refresh()
}

// The server removes everything, including this phone's push token, so there's nothing to
// unregister first.
func deleteAccount() async -> Bool {
    guard let token = SessionStore.load() else { return false }
    let url = URL(string: "https://hongyeon-api.onrender.com/me")!
    var request = URLRequest(url: url)
    request.httpMethod = "DELETE"
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

    do {
        let (_, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return false }
        SessionStore.clear()
        await AppState.shared.refresh()
        return true
    } catch {
        print("Account deletion failed: \(error.localizedDescription)")
        return false
    }
}
