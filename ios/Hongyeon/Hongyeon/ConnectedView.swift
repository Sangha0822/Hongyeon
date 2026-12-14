//
//  ConnectedView.swift
//  Hongyeon
//

import SwiftUI

// A short celebration shown once to both partners right after pairing: the two loose ends
// from Partner choice meet and tie into a bow.
struct ConnectedView: View {
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 12) {
                    OnboardingProgress(step: 3)

                    KnotArt(leftName: appState.displayName ?? "You",
                            rightName: appState.partnerName ?? "Your partner")
                        .padding(.vertical, 24)

                    Text("Two ends,\nnow \(Text("one thread.").italic().foregroundStyle(Theme.accent))")
                        .font(Theme.heroHeadlineFont)
                        .foregroundColor(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    Text("Connected on \(Date().formatted(.dateTime.month(.wide).day().year()))")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                }
                .padding(.top, 8)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                appState.justConnected = false
            } label: {
                HStack(spacing: 10) {
                    Text("Continue")
                    Image(systemName: "arrow.right")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 32)
            .padding(.bottom, 16)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavWordmark()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

// The two ends come in from the screen edges with a name at each, tie into a bow with a soft
// tap, then hang and sway a little.
private struct KnotArt: View {
    let leftName: String
    let rightName: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var namesShown = false
    @State private var endsDrawn: CGFloat = 0
    @State private var bowDrawn: CGFloat = 0
    @State private var knotted = false
    @State private var sway = false

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size

            ZStack {
                ForEach([KnotPart.leftEnd, .rightEnd], id: \.self) { part in
                    KnotShape(part: part)
                        .trim(from: 0, to: endsDrawn)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                }
                ForEach([KnotPart.bow, .tails], id: \.self) { part in
                    KnotShape(part: part)
                        .trim(from: 0, to: bowDrawn)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                }
                Circle()
                    .fill(Theme.threadDeep)
                    .frame(width: size.width * 0.034, height: size.width * 0.034)
                    .position(x: size.width * 0.5, y: size.height * 75 / 120)
                    .scaleEffect(knotted ? 1 : 0.01, anchor: UnitPoint(x: 0.5, y: 75 / 120))

                name(leftName, at: CGPoint(x: size.width * 0.17, y: size.height * 0.2))
                name(rightName, at: CGPoint(x: size.width * 0.83, y: size.height * 0.17))
            }
            .rotationEffect(.degrees(sway ? 1.2 : -1.2), anchor: UnitPoint(x: 0.5, y: 0.2))
        }
        .aspectRatio(200 / 120, contentMode: .fit)
        .accessibilityHidden(true)
        .sensoryFeedback(.impact(weight: .light), trigger: knotted)
        .task {
            guard !reduceMotion else {
                namesShown = true
                endsDrawn = 1
                bowDrawn = 1
                knotted = true
                return
            }
            withAnimation(.easeOut(duration: 0.4)) { namesShown = true }
            withAnimation(.easeInOut(duration: 1.1).delay(0.2)) { endsDrawn = 1 }
            try? await Task.sleep(for: .seconds(1.3))
            withAnimation(.easeInOut(duration: 0.5)) { bowDrawn = 1 }
            try? await Task.sleep(for: .seconds(0.45))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { knotted = true }
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { sway = true }
        }
    }

    private func name(_ text: String, at point: CGPoint) -> some View {
        Text(text)
            .font(Theme.handwrittenFont)
            .foregroundColor(Theme.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .position(point)
            .opacity(namesShown ? 1 : 0)
    }
}

private enum KnotPart { case leftEnd, rightEnd, bow, tails }

// Drawn on a 200 x 120 artboard: each end runs in from its edge to the middle, where a bow sits.
private struct KnotShape: Shape {
    let part: KnotPart

    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width / 200, y: rect.minY + y * rect.height / 120)
        }
        var path = Path()
        switch part {
        case .leftEnd:
            path.move(to: p(-6, 40))
            path.addCurve(to: p(92, 74), control1: p(30, 40), control2: p(60, 80))
        case .rightEnd:
            path.move(to: p(206, 36))
            path.addCurve(to: p(108, 74), control1: p(170, 36), control2: p(140, 80))
        case .bow:
            path.move(to: p(100, 74))
            path.addCurve(to: p(100, 76), control1: p(86, 58), control2: p(78, 84))
            path.addCurve(to: p(100, 74), control1: p(122, 84), control2: p(114, 58))
        case .tails:
            path.move(to: p(99, 77))
            path.addLine(to: p(92, 94))
            path.move(to: p(101, 77))
            path.addLine(to: p(109, 93))
        }
        return path
    }
}

#Preview {
    NavigationStack {
        ConnectedView()
    }
}
