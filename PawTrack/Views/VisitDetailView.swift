//
//  VisitDetailView.swift
//  PawTrack
//
//  Created by Rumiya Murtazina on 4/19/26.
//

import SwiftUI

struct VisitDetailView: View {
    let viewModel: VisitListViewModel
    let visitID: Visit.ID

    private var visit: Visit? {
        viewModel.visit(withID: visitID)
    }

    var body: some View {
        Group {
            if let visit {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header(for: visit)
                        visitInformation(for: visit)
                        transitionSection(for: visit)
                        notesSection(for: visit)
                        photosSection(for: visit)
                    }
                    .padding()
                }
            } else {
                ContentUnavailableView(
                    "Visit Not Found",
                    systemImage: "calendar.badge.exclamationmark",
                    description: Text("This visit is no longer available.")
                )
            }
        }
        .navigationTitle(visit?.displayPetName ?? "Visit")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(for visit: Visit) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(visit.displayPetName)
                    .font(.largeTitle.bold())

                Spacer()

                StatusBadge(status: visit.status)
            }

            Text(visit.petType.capitalized)
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }

    private func visitInformation(for visit: Visit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Visit Information")

            DetailRow(title: "Owner", value: visit.ownerName)
            DetailRow(title: "Address", value: visit.displayAddress)
            DetailRow(title: "Scheduled", value: timeWindowText(for: visit))
            DetailRow(title: "Status", value: visit.status.displayName)
        }
    }

    private func transitionSection(for visit: Visit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Status Transitions")

            VStack(alignment: .leading, spacing: 10) {
                TransitionRow(
                    status: .upcoming,
                    timestamp: nil,
                    isCurrent: visit.status == .upcoming,
                    isAvailable: false
                )
                TransitionRow(
                    status: .enRoute,
                    timestamp: visit.enRouteAt,
                    isCurrent: visit.status == .enRoute,
                    isAvailable: visit.status.nextStatus == .enRoute
                )
                TransitionRow(
                    status: .inProgress,
                    timestamp: visit.startedAt,
                    isCurrent: visit.status == .inProgress,
                    isAvailable: visit.status.nextStatus == .inProgress
                )
                TransitionRow(
                    status: .completed,
                    timestamp: visit.completedAt,
                    isCurrent: visit.status == .completed,
                    isAvailable: visit.status.nextStatus == .completed
                )
            }

            if let nextStatus = visit.status.nextStatus {
                Button {
                    viewModel.advanceStatus(for: visit.id)
                } label: {
                    Text("Mark \(nextStatus.displayName)")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text(visit.status == .completed ? "Visit completed." : "No status changes available.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            }
        }
    }

    private func notesSection(for visit: Visit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Care Notes")
            Text(visit.notes)
                .font(.body)
                .foregroundStyle(.primary)

            if let specialInstructions = visit.specialInstructions, !specialInstructions.isEmpty {
                DetailRow(title: "Special Instructions", value: specialInstructions)
            }
        }
    }

    private func photosSection(for visit: Visit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Photos")

            if visit.photos.isEmpty {
                Text("No photos yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(visit.photos, id: \.self) { photo in
                        Label(photo, systemImage: "photo")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func timeWindowText(for visit: Visit) -> String {
        guard let scheduledWindow = visit.scheduledWindow else {
            return "Time unavailable"
        }

        guard scheduledWindow.end >= scheduledWindow.start else {
            return "Time unavailable"
        }

        let start = scheduledWindow.start.formatted(date: .abbreviated, time: .shortened)
        let end = scheduledWindow.end.formatted(date: .omitted, time: .shortened)
        return "\(start) - \(end)"
    }
}

private struct SectionTitle: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.primary)
    }
}

private struct DetailRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value.isEmpty ? "Unavailable" : value)
                .font(.body)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct TransitionRow: View {
    let status: VisitStatus
    let timestamp: Date?
    let isCurrent: Bool
    let isAvailable: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(status.displayName)
                    .font(.subheadline.weight(.semibold))

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(12)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var iconName: String {
        if timestamp != nil || isCurrent {
            return "checkmark.circle.fill"
        }

        return isAvailable ? "arrow.forward.circle.fill" : "circle"
    }

    private var iconColor: Color {
        if timestamp != nil || isCurrent {
            return .green
        }

        return isAvailable ? .blue : .secondary
    }

    private var subtitle: String {
        if let timestamp {
            return timestamp.formatted(date: .abbreviated, time: .shortened)
        }

        if isCurrent {
            return "Current status"
        }

        if isAvailable {
            return "Available next"
        }

        return "Not available yet"
    }

    private var backgroundColor: Color {
        if isAvailable {
            return Color.blue.opacity(0.1)
        }

        if isCurrent {
            return Color.green.opacity(0.1)
        }

        return Color.secondary.opacity(0.08)
    }
}

#Preview {
    let viewModel = VisitListViewModel()
    VisitDetailView(viewModel: viewModel, visitID: "v_001")
}
