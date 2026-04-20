//
//  VisitListView.swift
//  PawTrack
//
//  Created by Rumiya Murtazina on 4/19/26.
//

import SwiftUI
import SwiftData

extension Date {
    static func todayInterval(calendar: Calendar = .current, now: Date = Date()) -> DateInterval {
        calendar.dateInterval(of: .day, for: now)!
    }
}

struct VisitListView: View {
    @Environment(DataLoader.self) private var dataLoader
    @Query private var visits: [Visit]

    init() {
        let today = Date.todayInterval()
        let startOfToday = today.start
        let endOfToday = today.end
        _visits = Query(filter: #Predicate<Visit> { visit in
            if let scheduledStart = visit.scheduledStart {
                scheduledStart >= startOfToday && scheduledStart < endOfToday
            } else {
                false
            }
        }, sort: [SortDescriptor(\Visit.scheduledStart), SortDescriptor(\Visit.scheduledEnd)])
    }

    var body: some View {
        NavigationStack {
            Group {
                if dataLoader.isLoading && visits.isEmpty {
                    ProgressView("Loading visits")
                } else if let errorMessage = dataLoader.errorMessage, visits.isEmpty {
                    ContentUnavailableView(
                        "Unable to Load Visits",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    )
                } else if visits.isEmpty {
                    ContentUnavailableView(
                        "No Visits Today",
                        systemImage: "calendar",
                        description: Text("You're clear for today.")
                    )
                } else {
                    List(visits) { visit in
                        NavigationLink(value: visit) {
                            VisitRowView(visit: visit)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Today's Visits")
            .toolbar {
                if dataLoader.isLoading && !visits.isEmpty {
                    ProgressView()
                }
            }
            .refreshable {
                await dataLoader.reload()
            }
            .task {
                await dataLoader.loadIfNeeded()
            }
            .navigationDestination(for: Visit.self) { visit in
                VisitDetailView(visit: visit)
            }
        }
    }
}

private struct VisitRowView: View {
    let visit: Visit

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(visit.displayPetName)
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer()

                StatusBadge(status: visit.status)
            }

            Label(visit.displayAddress, systemImage: "mappin.and.ellipse")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Label(timeWindowText, systemImage: "clock")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }

    private var timeWindowText: String {
        guard let scheduledStart = visit.scheduledStart, let scheduledEnd = visit.scheduledEnd else {
            return "Time unavailable"
        }

        guard scheduledEnd >= scheduledStart else {
            return "Time unavailable"
        }

        return "\(scheduledStart.formatted(date: .omitted, time: .shortened)) - \(scheduledEnd.formatted(date: .omitted, time: .shortened))"
    }
}

struct StatusBadge: View {
    let status: VisitStatus

    var body: some View {
        Text(status.displayName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var foregroundColor: Color {
        switch status {
        case .upcoming:
            return .blue
        case .enRoute:
            return .orange
        case .inProgress:
            return .green
        case .completed:
            return .secondary
        case .cancelled:
            return .red
        }
    }

    private var backgroundColor: Color {
        foregroundColor.opacity(0.14)
    }
}

#Preview {
    let modelContainer = try! ModelContainer(for: Visit.self, Photo.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))

    VisitListView()
        .modelContainer(modelContainer)
        .environment(DataLoader(modelContainer: modelContainer))
}
