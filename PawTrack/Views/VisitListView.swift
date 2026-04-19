//
//  VisitListView.swift
//  PawTrack
//
//  Created by Rumiya Murtazina on 4/19/26.
//

import SwiftUI

struct VisitListView: View {
    let viewModel: VisitListViewModel

    private var todaysVisits: [Visit] {
        viewModel.visits(on: Date())
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.visits.isEmpty {
                    ProgressView("Loading visits")
                } else if let errorMessage = viewModel.errorMessage, viewModel.visits.isEmpty {
                    ContentUnavailableView(
                        "Unable to Load Visits",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    )
                } else if todaysVisits.isEmpty {
                    ContentUnavailableView(
                        "No Visits Today",
                        systemImage: "calendar",
                        description: Text("You're clear for today.")
                    )
                } else {
                    List(todaysVisits) { visit in
                        NavigationLink(value: visit.id) {
                            VisitRowView(visit: visit)
                        }
                    }
                    .listStyle(.plain)
                    .padding()
                }
            }
            .navigationTitle("Today's Visits")
            .toolbar {
                if viewModel.isLoading && !viewModel.visits.isEmpty {
                    ProgressView()
                }
            }
            .refreshable {
                await viewModel.refreshVisits()
            }
            .task {
                if viewModel.visits.isEmpty {
                    await viewModel.fetchVisits()
                }
            }
            .navigationDestination(for: Visit.ID.self) { visitID in
                VisitDetailView(viewModel: viewModel, visitID: visitID)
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
        guard let scheduledWindow = visit.scheduledWindow else {
            return "Time unavailable"
        }

        guard scheduledWindow.end >= scheduledWindow.start else {
            return "Time unavailable"
        }

        return "\(scheduledWindow.start.formatted(date: .omitted, time: .shortened)) - \(scheduledWindow.end.formatted(date: .omitted, time: .shortened))"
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
    VisitListView(viewModel: VisitListViewModel())
}
