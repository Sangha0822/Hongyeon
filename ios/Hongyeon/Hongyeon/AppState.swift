//
//  AppState.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 9/19/26.
//

import Foundation
import Combine

enum AccountStatus {
    case checking     // launch: waiting for the server's answer
    case signedOut    // no token, or the server rejected it (401)
    case needsName    // signed in, but the account has no name yet
    case unpaired
    case paired
    case unreachable  // couldn't reach the server, and there's no earlier answer
}

// What /me said, boiled down to what decides the screen.
enum MeResponse: Equatable {
    case ok(paired: Bool, hasName: Bool)
    case signedOut // no saved session, or the server rejected it (401)
    case failed    // no connection, or the server answered with something else
}

// Which screen the app shows after asking the server who I am. A failure never signs anyone out
// or moves them: only a launch with no earlier answer shows "couldn't reach Hongyeon".
func nextStatus(after response: MeResponse, current: AccountStatus) -> AccountStatus {
    switch response {
    case .ok(let paired, let hasName):
        guard hasName else { return .needsName }
        return paired ? .paired : .unpaired
    case .signedOut:
        return .signedOut
    case .failed:
        return current == .checking ? .unreachable : current
    }
}

// Set while this phone's account is paired, so a later "unpaired" that this phone didn't ask for
// can be recognised as the partner disconnecting, even across app launches.
let wasPairedKey = "wasPaired"

// Hearts from my partner, shown as one heart jar.
struct IncomingNudge: Equatable {
    var id = UUID() // a new jar; more hearts for the same jar keep its id
    let count: Int
    let from: String
}

@MainActor
class AppState: ObservableObject {
    static let shared = AppState()

    @Published var status: AccountStatus = .checking
    @Published var partnerDisconnected = false // shown once on the choice screen
    @Published var justConnected = false // shows "You're connected" once, right after pairing
    @Published var displayName: String?
    @Published var partnerName: String?
    @Published var anniversary: String? // the couple's "yyyy-MM-dd", or nil if not set
    @Published var sharingPaused = false // I've paused sharing my location
    @Published var incomingNudge: IncomingNudge? // plays the heart jar once, then cleared
    @Published var plans: [Plan] = []
    @Published var myID: String?

    // Saves on the server first, then updates the list here. Returns whether it worked.
    func savePlan(_ plan: Plan, isNew: Bool) async -> Bool {
        guard let saved = await sendPlan(plan, isNew: isNew) else { return false }
        if let index = plans.firstIndex(where: { $0.id == saved.id }) {
            plans[index] = saved
        } else {
            plans.append(saved)
        }
        return true
    }

    func deletePlan(_ plan: Plan) async -> Bool {
        guard await removePlan(id: plan.id) else { return false }
        plans.removeAll { $0.id == plan.id }
        return true
    }

    // Hearts arriving while a jar is still on screen fly into that same jar.
    func showHearts(_ count: Int, from: String) {
        if let current = incomingNudge {
            incomingNudge = IncomingNudge(id: current.id, count: current.count + count, from: from)
        } else {
            incomingNudge = IncomingNudge(count: count, from: from)
        }
    }

    func refresh() async {
        guard let token = SessionStore.load() else {
            status = nextStatus(after: .signedOut, current: status)
            notePairingChange()
            print("AppState refreshed: signedOut (no token)")
            return
        }

        let url = URL(string: "https://hongyeon-api.onrender.com/me")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode

            if statusCode == 401 {
                // The saved session expired or is invalid - sign out instead of pretending.
                SessionStore.clear()
                status = nextStatus(after: .signedOut, current: status)
            } else if statusCode == 200 {
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                let paired = json?["paired"] as? Bool ?? false
                let hasName = json?["display_name"] is String
                myID = json?["id"] as? String
                displayName = json?["display_name"] as? String
                partnerName = json?["partner_name"] as? String
                anniversary = json?["anniversary"] as? String
                sharingPaused = json?["sharing_paused"] as? Bool ?? false
                let draftName = UserDefaults.standard.string(forKey: draftNameKey) ?? ""

                var named = hasName
                if hasName {
                    // Never overwrite a name the account already has; the draft is just dropped.
                    UserDefaults.standard.removeObject(forKey: draftNameKey)
                } else if !draftName.isEmpty, await saveName(draftName) {
                    // A new user: the name typed before sign-in is now on the account.
                    UserDefaults.standard.removeObject(forKey: draftNameKey)
                    named = true
                }
                status = nextStatus(after: .ok(paired: paired, hasName: named), current: status)

                await saveDraftAnniversary(accountHasOne: json?["anniversary"] is String, paired: paired)

                // A failed load keeps the plans we have rather than emptying Home.
                if paired {
                    plans = await fetchPlans() ?? plans
                } else {
                    plans = []
                }
            } else {
                status = nextStatus(after: .failed, current: status)
            }
        } catch {
            print("Failed to refresh app state: \(error.localizedDescription)")
            status = nextStatus(after: .failed, current: status)
        }
        notePairingChange()
        print("AppState refreshed: \(status)")
    }

    // Paired → unpaired without this phone asking for it means the partner disconnected.
    // unpairPartner() clears the note first, so the phone that tapped Disconnect sees nothing.
    private func notePairingChange() {
        let defaults = UserDefaults.standard
        switch status {
        case .paired:
            // Not paired the last time this phone checked, so the pairing just happened.
            if !defaults.bool(forKey: wasPairedKey) {
                justConnected = true
            }
            defaults.set(true, forKey: wasPairedKey)
            partnerDisconnected = false
        case .unpaired where defaults.bool(forKey: wasPairedKey):
            defaults.removeObject(forKey: wasPairedKey)
            partnerDisconnected = true
        case .signedOut:
            defaults.removeObject(forKey: wasPairedKey)
            partnerDisconnected = false
            justConnected = false
        default:
            break
        }
    }

    // The date picked before sign-in. A date already on the account wins, and once paired the
    // couple's date is settled, so a late save would give the two partners different dates.
    // A failed save keeps the draft for the next refresh; the date is optional, so it never blocks.
    private func saveDraftAnniversary(accountHasOne: Bool, paired: Bool) async {
        guard let draft = UserDefaults.standard.string(forKey: draftAnniversaryKey) else { return }

        if accountHasOne || paired {
            UserDefaults.standard.removeObject(forKey: draftAnniversaryKey)
        } else if await saveAnniversary(draft) {
            UserDefaults.standard.removeObject(forKey: draftAnniversaryKey)
        }
    }

    // One failed request shouldn't replace an answer we already have
    // (e.g. a silent push waking the app with a weak connection).

}
