//
//  MeetupHero.swift
//  Hongyeon
//

import SwiftUI

// Candidates for the next-meetup card, switched in the dev menu while I compare them (#199).
enum HeroStyle: String, CaseIterable {
    case ticket, flip
}

let heroStyleKey = "heroStyle"

// The next time we meet, counted down at the top of Home.
struct MeetupHero: View {
    let plan: Plan
    let today: Date

    @AppStorage(heroStyleKey) private var style: HeroStyle = .ticket

    var body: some View {
        switch style {
        case .ticket: TicketHero(plan: plan, timing: planTiming(plan, today: today))
        case .flip: FlipHero(plan: plan, timing: planTiming(plan, today: today))
        }
    }
}

// "18" / "DAYS", "TODAY", or "DAY 3" / "OF 8" during the visit.
private func countdownParts(_ timing: PlanTiming?) -> (big: String, small: String) {
    switch timing {
    case .upcoming(let days)?: ("\(days)", days == 1 ? "DAY" : "DAYS")
    case .ongoing(let day, let length)?: ("DAY \(day)", "OF \(length)")
    default: ("TODAY", "WE MEET")
    }
}

private func dayText(_ day: String) -> String {
    anniversaryFormatter.date(from: day)?.formatted(.dateTime.month(.abbreviated).day()).uppercased() ?? ""
}

// A paper ticket to each other: both names, the plan, its dates, and a torn-off stub counting down.
private struct TicketHero: View {
    let plan: Plan
    let timing: PlanTiming?
    @ObservedObject private var appState = AppState.shared

    private let stubWidth: CGFloat = 94

    var body: some View {
        let parts = countdownParts(timing)

        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text((appState.displayName ?? "Me").uppercased())
                    Image(systemName: "airplane")
                        .foregroundColor(Theme.accent)
                    Text((appState.partnerName ?? "You").uppercased())
                }
                .font(.system(size: 13, weight: .bold))
                .tracking(2)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

                Text(plan.title)
                    .font(Theme.taglineFont)
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(2)

                if let place = plan.place {
                    Text(place.uppercased())
                        .font(.caption2.weight(.semibold))
                        .tracking(1.5)
                        .foregroundColor(Theme.textSecondary)
                }

                HStack(spacing: 20) {
                    field(plan.end == nil ? "ON" : "FROM", dayText(plan.start))
                    if let end = plan.end {
                        field("TO", dayText(end))
                    }
                }
                .padding(.top, 4)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)

            // The tear line.
            Rectangle()
                .fill(.clear)
                .frame(width: 1)
                .overlay(Line().stroke(Theme.line, style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])))
                .padding(.vertical, 14)

            VStack(spacing: 2) {
                Text(parts.big)
                    .font(parts.big.first?.isNumber == true ? Theme.bigNumberFont : .custom("CormorantGaramond-Medium", size: 26))
                    .foregroundColor(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(parts.small)
                    .font(.caption2.weight(.semibold))
                    .tracking(2)
                    .foregroundColor(Theme.textSecondary)
                if plan.isTentative {
                    Text("MAYBE")
                        .font(.caption2.weight(.bold))
                        .tracking(1.5)
                        .foregroundColor(Theme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.accent, lineWidth: 1))
                        .rotationEffect(.degrees(-8))
                        .padding(.top, 6)
                }
            }
            .frame(width: stubWidth)
            .padding(.vertical, 18)
        }
        .background(TicketShape(stubWidth: stubWidth).fill(Theme.cardBackground))
        .overlay(TicketShape(stubWidth: stubWidth).stroke(Theme.line, lineWidth: 1))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func field(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .tracking(1.5)
                .foregroundColor(Theme.textSecondary)
            Text(value)
                .font(Theme.captionFont.weight(.bold))
                .foregroundColor(Theme.textPrimary)
        }
    }

    private var accessibilityText: String {
        let parts = countdownParts(timing)
        return "\(plan.title), \(planDateText(plan)). \(parts.big.lowercased()) \(parts.small.lowercased())"
            + (plan.isTentative ? ", not sure yet" : "")
    }
}

// A ticket outline with a half-circle notch above and below the tear line.
private struct TicketShape: Shape {
    let stubWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        let notch: CGFloat = 9
        let x = rect.maxX - stubWidth
        var notches = Path()
        notches.addEllipse(in: CGRect(x: x - notch, y: rect.minY - notch, width: notch * 2, height: notch * 2))
        notches.addEllipse(in: CGRect(x: x - notch, y: rect.maxY - notch, width: notch * 2, height: notch * 2))
        return Path(roundedRect: rect, cornerRadius: 16).subtracting(notches)
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

// Paper flip-clock tiles counting down, from Polarsteps. They flip in once when Home appears.
private struct FlipHero: View {
    let plan: Plan
    let timing: PlanTiming?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                    FlipTile(text: tile, index: index)
                }
            }

            Text(words)
                .font(Theme.handwrittenFont)
                .foregroundColor(Theme.accent)

            Text(([plan.place].compactMap { $0 } + [planDateText(plan)]).joined(separator: " · ")
                 + (plan.isTentative ? " · not sure yet" : ""))
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(plan.isTentative ? 0.75 : 1)
        .accessibilityElement(children: .combine)
    }

    // One tile per digit, or a word on the day and during the visit.
    private var tiles: [String] {
        switch timing {
        case .upcoming(let days)?: "\(days)".map(String.init)
        case .ongoing(let day, _)?: ["DAY", "\(day)"]
        default: ["TODAY"]
        }
    }

    private var words: String {
        switch timing {
        case .upcoming(let days)?: "\(days == 1 ? "day" : "days") until \(plan.title)"
        case .ongoing(_, let length)?: "of \(length) · \(plan.title) ♡"
        default: "we meet ♡ · \(plan.title)"
        }
    }
}

private struct FlipTile: View {
    let text: String
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flipped = false

    var body: some View {
        Text(text)
            .font(.custom("CormorantGaramond-Medium", size: text.count > 2 ? 30 : 56))
            .foregroundColor(Theme.textPrimary)
            .padding(.horizontal, text.count > 2 ? 14 : 0)
            .frame(minWidth: 54, minHeight: 74)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 10))
            .overlay(Rectangle().fill(Theme.background).frame(height: 2)) // the fold
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 4, y: 3)
            .rotation3DEffect(.degrees(flipped ? 0 : -90), axis: (x: 1, y: 0, z: 0), anchor: .center, perspective: 0.5)
            .onAppear {
                if reduceMotion {
                    flipped = true
                } else {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.15 * Double(index))) {
                        flipped = true
                    }
                }
            }
    }
}
