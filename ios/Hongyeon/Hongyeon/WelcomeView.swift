//
//  WelcomeView.swift
//  Hongyeon
//

import SwiftUI

// On trial (#142): a second Welcome slide with the thread between "you" and "them".
// Switched in the dev menu; the slide stays only if it feels right on the phone.
let welcomeSlideTwoTrialKey = "trialWelcomeSlideTwo"

// First screen for anyone who isn't signed in.
struct WelcomeView: View {
    @AppStorage(welcomeSlideTwoTrialKey) private var showsSlideTwo = true
    @State private var slide = 0

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Text("Hongyeon")
                    .font(Theme.wordmarkFont)
                    .foregroundColor(Theme.textPrimary)
                    .padding(.top, 8)

                if showsSlideTwo {
                    TabView(selection: $slide) {
                        heartSlide.tag(0)
                        threadSlide.tag(1)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))

                    pageDots
                        .padding(.bottom, 20)
                } else {
                    heartSlide
                }

                VStack(spacing: 10) {
                    NavigationLink {
                        NameView()
                    } label: {
                        Text("Get started")
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    NavigationLink {
                        SignInView(isReturning: true)
                    } label: {
                        Text("I already have an account")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.horizontal, 32)
            }
            .padding(.bottom, 24)
        }
        // Welcome has no text field. Without this, swiping back from the Name screen while
        // its keyboard is still up squeezes Welcome above the keyboard, then slides it down.
        .ignoresSafeArea(.keyboard)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var heartSlide: some View {
        VStack(spacing: 0) {
            Spacer()

            Text("However far,\nthe thread \(Text("holds.").italic().foregroundStyle(Theme.accent))")
                .font(Theme.heroHeadlineFont)
                .foregroundColor(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            ThreadHeartArt()
                .frame(width: 240)
                .padding(.vertical, 24)

            // Where the name comes from.
            Text("홍연 · 紅緣 · the red thread of fate")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)

            Spacer()
            Spacer()
        }
    }

    private var threadSlide: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()

            YouAndThemThread(isShown: slide == 1)
                .frame(height: 170)

            Text("Close, however \(Text("far.").italic().foregroundStyle(Theme.accent))")
                .font(Theme.heroHeadlineFont)
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 32)
                .padding(.top, 24)

            Text("See how far apart you are, and which way to turn.")
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textSecondary)
                .padding(.horizontal, 32)
                .padding(.top, 8)

            Spacer()
            Spacer()
        }
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<2) { index in
                Capsule()
                    .fill(index == slide ? Theme.accent : Theme.line)
                    .frame(width: index == slide ? 18 : 7, height: 7)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: slide)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(slide + 1) of 2")
    }
}

// A thread running off both edges of the screen, with a dot for each of you.
// It draws in from "you" to "them" each time the slide comes into view.
private struct YouAndThemThread: View {
    let isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let you = CGPoint(x: width * 0.18, y: height * 0.62)
            let them = CGPoint(x: width * 0.84, y: height * 0.22)

            ZStack {
                AcrossThread()
                    .trim(from: 0, to: drawn)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))

                end(label: "you", at: you, visible: drawn > 0.15)
                end(label: "them", at: them, visible: drawn > 0.85)
            }
        }
        .accessibilityHidden(true)
        .onChange(of: isShown, initial: true) { _, shown in
            guard shown else { return }
            if reduceMotion {
                drawn = 1
            } else {
                drawn = 0
                withAnimation(.easeInOut(duration: 1.4)) { drawn = 1 }
            }
        }
    }

    private func end(label: String, at point: CGPoint, visible: Bool) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(Theme.accent)
                .frame(width: 10, height: 10)
            Text(label)
                .font(Theme.handwrittenFont)
                .foregroundColor(Theme.textSecondary)
        }
        .position(x: point.x, y: point.y + 14)
        .opacity(visible ? 1 : 0)
        .animation(.easeOut(duration: 0.3), value: visible)
    }
}

// From off the left edge, through "you" and "them", and off the right edge.
private struct AcrossThread: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(-0.05, 0.9))
        path.addCurve(to: p(0.18, 0.62), control1: p(0.04, 0.82), control2: p(0.1, 0.66))
        path.addCurve(to: p(0.5, 0.55), control1: p(0.28, 0.56), control2: p(0.36, 0.95))
        path.addCurve(to: p(0.84, 0.22), control1: p(0.64, 0.2), control2: p(0.72, 0.24))
        path.addCurve(to: p(1.05, 0.35), control1: p(0.94, 0.2), control2: p(1.0, 0.3))
        return path
    }
}

#Preview {
    NavigationStack {
        WelcomeView()
    }
}

#Preview("Large text") {
    NavigationStack {
        WelcomeView()
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
