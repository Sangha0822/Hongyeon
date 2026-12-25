//
//  CompassView.swift
//  Hongyeon
//

import SwiftUI
import CoreLocation

// After this long without an update, a partner may well have moved, so the compass stops looking sure.
let staleLocationAge: TimeInterval = 3 * 60 * 60

func isLocationStale(updatedAt: Date, now: Date) -> Bool {
    now.timeIntervalSince(updatedAt) > staleLocationAge
}

// The turn, in degrees, that takes the needle from `current` to `target` the shorter way round,
// so it never spins almost a full circle when the bearing crosses north.
func shortestTurn(from current: Double, to target: Double) -> Double {
    var delta = (target - current).truncatingRemainder(dividingBy: 360)
    if delta > 180 {
        delta -= 360
    } else if delta < -180 {
        delta += 360
    }
    return delta
}

// Degrees clockwise from north (0 to 360) to face `target` from `origin`: the initial great-circle
// bearing, so it stays right over long distances and across the date line.
func bearing(from origin: CLLocationCoordinate2D, to target: CLLocationCoordinate2D) -> Double {
    let lat1 = origin.latitude * .pi / 180
    let lat2 = target.latitude * .pi / 180
    let deltaLon = (target.longitude - origin.longitude) * .pi / 180

    let y = sin(deltaLon) * cos(lat2)
    let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLon)
    let degrees = atan2(y, x) * 180 / .pi
    return (degrees + 360).truncatingRemainder(dividingBy: 360)
}

// "3 mi" or "5 km" in the phone's own units, with feet or metres up close.
func distanceText(meters: Double, locale: Locale = .current) -> String {
    let formatter = MeasurementFormatter()
    formatter.locale = locale
    formatter.unitOptions = .naturalScale
    formatter.numberFormatter.maximumFractionDigits = 0
    return formatter.string(from: Measurement(value: meters, unit: UnitLength.meters))
}

struct CompassView: View {
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var appState = AppState.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var partnerStatus: PartnerLocationStatus? = nil
    @State private var displayedBearing: Double = 0
    @State private var isChecking = true
    @State private var partnerPaused = false
    @State private var partnerPausedSince: Date?
    @State private var isTogglingPause = false
    @State private var pauseFailed = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Text("Which way to \(Text(partnerName).italic().foregroundStyle(Theme.accent))")
                        .font(Theme.taglineFont)
                        .foregroundColor(Theme.textPrimary)
                        .multilineTextAlignment(.center)

                    if isLocationOff {
                        locationOffCard
                    } else {
                        // Re-drawn every minute, so "Updated … ago" and the stale fade keep up.
                        TimelineView(.everyMinute) { context in
                            compass(now: context.date)
                        }

                        pauseControl
                    }

                    if locationManager.keptWhileUsing {
                        whileUsingCard
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 24)
            }
            .refreshable {
                await refreshPartnerStatus()
            }
        }
        .task {
            await refreshPartnerStatus()
        }
        // Turning location on in Settings brings the user back here; fetch right away.
        .onChange(of: locationManager.authorizationStatus) { _, _ in
            if !isLocationOff {
                Task { await refreshPartnerStatus() }
            }
        }
        .onChange(of: bearingDegrees) { _, newValue in
            guard let newValue else { return }
            let turn = shortestTurn(from: displayedBearing, to: newValue)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.0)) {
                displayedBearing += turn
            }
        }
    }

    private func compass(now: Date) -> some View {
        let stale = partnerStatus?.updatedAt.map { isLocationStale(updatedAt: $0, now: now) } ?? false

        return VStack(spacing: 6) {
            CompassDial(rotation: displayedBearing, initial: partnerInitial,
                        showsNeedle: bearingDegrees != nil, isStale: stale)
                .frame(maxWidth: 280)
                .padding(.bottom, 14)
                .accessibilityElement()
                .accessibilityLabel(bearingDegrees.map { "Direction to \(partnerName): \(Int($0.rounded())) degrees from north" }
                                    ?? "Direction to \(partnerName) not known yet")

            if partnerPaused {
                Text("\(partnerName) paused sharing")
                    .font(Theme.taglineFont)
                    .foregroundColor(Theme.textPrimary)
                    .multilineTextAlignment(.center)
            } else if let distanceLabel {
                Text(distanceLabel)
                    .font(Theme.bigNumberFont)
                    .foregroundColor(Theme.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("apart from \(Text(partnerName).font(Theme.handwrittenFont).foregroundStyle(Theme.accent))")
                    .font(Theme.taglineFont)
                    .foregroundColor(Theme.textPrimary)
            } else if partnerStatus != nil {
                Text("Waiting for your location…")
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textSecondary)
            }

            freshnessLine(now: now, stale: stale)
                .padding(.top, 6)
        }
    }

    private func freshnessLine(now: Date, stale: Bool) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(stale ? Theme.textSecondary : Theme.accent)
                .frame(width: 7, height: 7)
                .animation(.easeInOut(duration: 0.3), value: stale)
                .accessibilityHidden(true)

            Text(freshnessText(now: now))
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)

            Text("·")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)
                .accessibilityHidden(true)

            Button("Refresh") {
                Task { await refreshPartnerStatus() }
            }
            .font(Theme.captionFont.weight(.semibold))
            .foregroundColor(Theme.accent)
            .frame(minHeight: 44)
        }
    }

    private func freshnessText(now: Date) -> String {
        if partnerPaused {
            return partnerPausedSince.map { "Paused since \($0.formatted(date: .omitted, time: .shortened))" } ?? "Paused"
        }
        guard let updatedAt = partnerStatus?.updatedAt else {
            return isChecking ? "Checking…" : "No location from \(partnerName) yet"
        }
        let formatter = RelativeDateTimeFormatter()
        return "Updated \(formatter.localizedString(for: updatedAt, relativeTo: now))"
    }

    private var partnerName: String {
        appState.partnerName ?? "your partner"
    }

    private var partnerInitial: String {
        appState.partnerName?.first.map { String($0).uppercased() } ?? "♡"
    }

    // iOS shows its location popup only once, so after a "no" the only way back is Settings.
    private var isLocationOff: Bool {
        locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted
    }

    private var whileUsingCard: some View {
        VStack(spacing: 6) {
            Text("Updates only while Hongyeon is open")
                .font(Theme.captionFont.weight(.semibold))
                .foregroundColor(Theme.textPrimary)

            Text("Set location to “Always” so \(partnerName) sees your distance even when the app is closed.")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)

            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(Theme.captionFont.weight(.semibold))
            .foregroundColor(Theme.accent)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private var locationOffCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "location.slash")
                .font(.system(size: 32))
                .foregroundColor(Theme.accent)
                .accessibilityHidden(true)

            Text("Location is off")
                .font(Theme.bodyFont.weight(.semibold))
                .foregroundColor(Theme.textPrimary)

            Text("Turn it on to see how far apart you are, and the direction to each other.")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)

            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.line, lineWidth: 1)
        )
    }

    private func refreshPartnerStatus() async {
        locationManager.requestLocation()
        // A failed request (no signal, cold server) keeps what's on screen.
        switch await fetchPartnerLocationStatus() {
        case .shared(let status)?:
            partnerStatus = status
            partnerPaused = false
        case .paused(let since)?:
            partnerStatus = nil // never show an old distance for someone who paused
            partnerPaused = true
            partnerPausedSince = since
        case .notSharedYet?:
            partnerStatus = nil
            partnerPaused = false
        case nil:
            break
        }
        isChecking = false
    }

    // My own pause: a quiet button while sharing, a card with Resume while paused.
    @ViewBuilder
    private var pauseControl: some View {
        if appState.sharingPaused {
            VStack(spacing: 8) {
                Text("You’ve paused sharing")
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundColor(Theme.textPrimary)
                Text("\(partnerName) can’t see your distance until you resume.")
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                Button(isTogglingPause ? "Resuming…" : "Resume sharing") {
                    setPaused(false)
                }
                .buttonStyle(PillButtonStyle())
                .disabled(isTogglingPause)
                .padding(.top, 4)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
        } else {
            Button {
                setPaused(true)
            } label: {
                Label(isTogglingPause ? "Pausing…" : "Pause sharing", systemImage: "pause.circle")
            }
            .font(Theme.captionFont.weight(.semibold))
            .foregroundColor(Theme.textSecondary)
            .frame(minHeight: 44)
            .disabled(isTogglingPause)
        }

        if pauseFailed {
            Text("Couldn’t update. Check your connection and try again.")
                .font(Theme.captionFont)
                .foregroundColor(Theme.accent)
        }
    }

    private func setPaused(_ paused: Bool) {
        isTogglingPause = true
        pauseFailed = false
        Task {
            pauseFailed = !(await locationManager.setPaused(paused))
            isTogglingPause = false
        }
    }

    private var distanceLabel: String? {
        guard let partnerStatus = partnerStatus, let myLocation = locationManager.lastLocation else { return nil }
        let partnerLocation = CLLocation(latitude: partnerStatus.lat, longitude: partnerStatus.lng)
        return distanceText(meters: myLocation.distance(from: partnerLocation))
    }

    private var bearingDegrees: Double? {
        guard let partnerStatus = partnerStatus, let myLocation = locationManager.lastLocation else { return nil }
        return bearing(from: myLocation.coordinate,
                       to: CLLocationCoordinate2D(latitude: partnerStatus.lat, longitude: partnerStatus.lng))
    }
}

// A paper dial with north at the top; the needle points the bearing to the partner,
// with their initial at its tip.
struct CompassDial: View {
    let rotation: Double
    let initial: String
    let showsNeedle: Bool
    let isStale: Bool

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)

            ZStack {
                Circle()
                    .fill(Theme.cardBackground)
                    .overlay(TexturedBackground().clipShape(Circle()))
                    .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                    .shadow(color: Theme.textPrimary.opacity(0.12), radius: 9, y: 10)

                Circle()
                    .stroke(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    .padding(size * 0.13)

                ForEach(0..<4) { quarter in
                    Capsule()
                        .fill(Theme.textSecondary)
                        .frame(width: 1.6, height: size * 0.05)
                        .offset(y: -size * 0.44)
                        .rotationEffect(.degrees(Double(quarter) * 90))
                }

                Text("N")
                    .font(.custom("CormorantGaramond-Medium", fixedSize: size * 0.065))
                    .foregroundColor(Theme.textSecondary)
                    .offset(y: -size * 0.33)

                ZStack {
                    NeedleShape(part: .tail)
                        .fill(Theme.blush.opacity(0.6))
                    NeedleShape(part: .point)
                        .fill(LinearGradient(colors: [Theme.threadDeep, Theme.accent], startPoint: .bottom, endPoint: .top))

                    Circle()
                        .fill(Theme.blossom)
                        .overlay(Circle().stroke(Theme.cardBackground, lineWidth: 3))
                        .overlay(
                            Text(initial)
                                .font(.custom("Caveat-Regular", fixedSize: size * 0.075))
                                .foregroundColor(Theme.threadDeep)
                        )
                        .frame(width: size * 0.11, height: size * 0.11)
                        .rotationEffect(.degrees(-rotation)) // keeps the initial upright
                        .offset(y: -size * 0.45)
                }
                .frame(width: size, height: size)
                .rotationEffect(.degrees(rotation))
                .opacity(showsNeedle ? (isStale ? 0.4 : 1) : 0)
                .animation(.easeInOut(duration: 0.3), value: isStale)

                Circle()
                    .fill(Theme.cardBackground)
                    .overlay(Circle().stroke(Theme.accent, lineWidth: 2))
                    .overlay(
                        Image(systemName: "heart.fill")
                            .font(.system(size: size * 0.04))
                            .foregroundColor(Theme.accent)
                    )
                    .frame(width: size * 0.1, height: size * 0.1)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// The needle's red point (toward the partner) and its pale tail, drawn in the dial's square.
struct NeedleShape: Shape {
    enum Part { case point, tail }
    let part: Part

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()

        switch part {
        case .point:
            path.move(to: CGPoint(x: center.x, y: center.y - size * 0.39))
            path.addLine(to: CGPoint(x: center.x + size * 0.04, y: center.y - size * 0.02))
            path.addLine(to: CGPoint(x: center.x, y: center.y + size * 0.015))
            path.addLine(to: CGPoint(x: center.x - size * 0.04, y: center.y - size * 0.02))
        case .tail:
            path.move(to: CGPoint(x: center.x, y: center.y + size * 0.015))
            path.addLine(to: CGPoint(x: center.x + size * 0.03, y: center.y - size * 0.015))
            path.addLine(to: CGPoint(x: center.x, y: center.y + size * 0.2))
            path.addLine(to: CGPoint(x: center.x - size * 0.03, y: center.y - size * 0.015))
        }
        path.closeSubpath()
        return path
    }
}

struct TexturedBackground: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 10
            let dotSize: CGFloat = 1.5

            var x: CGFloat = 0
            while x < size.width {
                var y: CGFloat = 0
                while y < size.height {
                    let rect = CGRect(x: x, y: y, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(Theme.accent.opacity(0.08)))
                    y += spacing
                }
                x += spacing
            }
        }
    }
}

#Preview("Large text") {
    CompassView()
        .environment(\.dynamicTypeSize, .accessibility3)
}
