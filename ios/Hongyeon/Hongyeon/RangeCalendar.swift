//
//  RangeCalendar.swift
//  Hongyeon
//

import SwiftUI

// A month calendar that picks one day or a range, like flight apps: tap the first day, then the
// last; the days between fill in. Apple's date picker only picks single dates.
struct RangeCalendar: View {
    @Binding var start: String? // "yyyy-MM-dd"; nil until the first tap
    @Binding var end: String?
    @State private var month: Date

    private let calendar = phoneCalendar()

    init(start: Binding<String?>, end: Binding<String?>) {
        _start = start
        _end = end
        let shown = start.wrappedValue.flatMap { anniversaryFormatter.date(from: $0) } ?? Date()
        _month = State(initialValue: phoneCalendar().dateInterval(of: .month, for: shown)?.start ?? shown)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                monthButton("chevron.left", by: -1, label: "Previous month")
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(Theme.bodyFont.weight(.semibold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                monthButton("chevron.right", by: 1, label: "Next month")
            }

            HStack(spacing: 0) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // A plain grid, not a lazy one: a lazy grid builds its cells on its own, so they didn't
            // slide in with the card. A month is at most 42 days, so laziness gains nothing.
            VStack(spacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, day in
                            if let day {
                                dayCell(day)
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: 40)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    // The month in weeks of seven, the last one padded with blanks.
    private var rows: [[Date?]] {
        var days = cells
        days += Array(repeating: nil, count: (7 - days.count % 7) % 7)
        return stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<$0 + 7]) }
    }

    // The month's days, with blanks before the 1st so it lands under its weekday.
    private var cells: [Date?] {
        guard let days = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let leading = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: leading) + days.compactMap {
            calendar.date(byAdding: .day, value: $0 - 1, to: month)
        }
    }

    private func monthButton(_ icon: String, by months: Int, label: String) -> some View {
        Button {
            if let next = calendar.date(byAdding: .month, value: months, to: month) {
                month = next
            }
        } label: {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundColor(Theme.accent)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }

    private func dayCell(_ date: Date) -> some View {
        let key = anniversaryFormatter.string(from: date)
        let isStart = key == start
        let isEnd = key == end
        let isBetween = start.flatMap { first in end.map { key > first && key < $0 } } ?? false
        let isToday = calendar.isDateInToday(date)

        return Button {
            (start, end) = rangeAfterTap(start: start, end: end, tapped: key)
        } label: {
            Text("\(calendar.component(.day, from: date))")
                .font(Theme.bodyFont.weight(isToday || isStart || isEnd ? .semibold : .regular))
                .foregroundColor(isStart || isEnd ? .white : isToday ? Theme.accent : Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background {
                    ZStack {
                        // The band joining the two ends: full under days between, half under each end.
                        if isBetween {
                            Theme.blossom
                        } else if isStart && end != nil {
                            HStack(spacing: 0) { Color.clear; Theme.blossom }
                        } else if isEnd {
                            HStack(spacing: 0) { Theme.blossom; Color.clear }
                        }
                        if isStart || isEnd {
                            Circle().fill(Theme.accent).frame(width: 38, height: 38)
                        } else if isToday {
                            // A thin ring: easy to spot, and never mistaken for a picked day.
                            Circle().stroke(Theme.accent.opacity(0.7), lineWidth: 1.3).frame(width: 36, height: 36)
                        }
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityAddTraits(isStart || isEnd ? .isSelected : [])
    }
}
