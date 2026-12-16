//
//  AppDelegate.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 8/31/26.
//

import UIKit
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UIApplication.shared.registerForRemoteNotifications()
        UNUserNotificationCenter.current().delegate = self
        LocationManager.shared.startSignificantLocationChanges()
        return true
    }
    

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("APNs device token: \(tokenString)")
        saveDeviceToken(tokenString)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Failed to register for remote notifications: \(error.localizedDescription)")
    }
    
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        let receivedAt = Date()
        print("Received remote notification at \(receivedAt), app state: \(application.applicationState.rawValue)")

        Task {
            await AppState.shared.refresh()
            await fetchPartnerLocation(receivedAt: receivedAt)
            completionHandler(.newData)
        }
    }

    // While the app is open the heart shower is the nudge, so no banner; the sound still plays
    // and it stays in Notification Center.
    // Completion-handler versions on purpose: iOS calls these off the main thread, and UIKit
    // crashes if the handler isn't called on the main thread, so both hop there first.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void) {
        let nudge = nudgeData(notification.request.content.userInfo)
        Task { @MainActor in
            playHeartShower(nudge)
            completionHandler([.list, .sound])
        }
    }

    // Opened from the notification: the shower waits until Home is on screen.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping @Sendable () -> Void) {
        let nudge = nudgeData(response.notification.request.content.userInfo)
        Task { @MainActor in
            playHeartShower(nudge)
            completionHandler()
        }
    }

    private nonisolated func nudgeData(_ userInfo: [AnyHashable: Any]) -> (count: Int, from: String)? {
        guard let nudge = userInfo["nudge"] as? [String: Any],
              let count = nudge["count"] as? Int,
              let from = nudge["from"] as? String else { return nil }
        return (count, from)
    }

    private func playHeartShower(_ nudge: (count: Int, from: String)?) {
        guard let nudge else { return }
        AppState.shared.incomingNudge = IncomingNudge(count: nudge.count, from: nudge.from)
    }

}
