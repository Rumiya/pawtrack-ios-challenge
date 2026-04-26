//
//  VisitDetailView.swift
//  PawTrack
//
//  Created by Rumiya Murtazina on 4/19/26.
//

import SwiftUI
import AVFoundation
import SwiftData
import UIKit
import CoreLocation
import MapKit

struct VisitDetailView: View {
    let visit: Visit

    @Environment(\.modelContext) private var modelContext
    @Query private var visits: [Visit]

    @State private var pickerSource: PhotoPickerSource?
    @State private var isShowingCameraSettingsAlert = false
    @State private var isShowingPhotoLibrary = false
    @State private var photoErrorMessage: String?

    var body: some View {
        Group {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header(for: visit)
                    visitInformation(for: visit)
                    if visit.hasUsableAddress {
                        VisitMapSection(visit: visit)
                    }
                    transitionSection(for: visit)
                    notesSection(for: visit)
                    photosSection(for: visit)
                }
                .padding()
            }
        }
        .navigationTitle(visit.displayPetName)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $pickerSource) { source in
            ImagePicker(sourceType: source.sourceType) { image in
                savePhoto(image)
            }.ignoresSafeArea()
        }
        .alert("Camera Access Needed", isPresented: $isShowingCameraSettingsAlert) {
            Button("Settings") {
                openSettings()
            }
            
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow camera access in Settings to capture visit photos.")
        }
        .alert("Photo Not Saved", isPresented: photoSaveErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(photoErrorMessage ?? "The selected photo could not be saved.")
        }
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
            HStack {
                DetailRow(title: "Owner", value: visit.ownerName)
                Button("Call", systemImage: "phone.fill") {}
                    .buttonBorderShape(.circle)
                    .buttonStyle(.borderedProminent)
                    .labelStyle(.iconOnly)
            }
            DetailRow(title: "Address", value: visit.displayAddress)
            DetailRow(title: "Scheduled", value: timeWindowText(for: visit))
        }
    }

    @ViewBuilder
    private func transitionSection(for visit: Visit) -> some View {
        let items = transitionItems(for: visit)

        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle("Visit Timeline")

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.status.rawValue) { index, item in
                    TransitionTimelineRow(
                        item: item,
                        isFirst: index == items.startIndex,
                        isLast: index == items.index(before: items.endIndex)
                    )
                }
            }

                if let nextStatus = visit.status.nextStatus {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            visit.advanceStatus()
                        }
                    } label: {
                        Text("Mark \(nextStatus.displayName)")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Text(terminalStatusText(for: visit))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                }
            }
        }
    }

    private func transitionItems(for visit: Visit) -> [TransitionTimelineItem] {
        var items: [TransitionTimelineItem] = []

        if visit.status == .cancelled {
            guard visit.enRouteAt != nil || visit.startedAt != nil else {
                return []
            }

            if let enRouteAt = visit.enRouteAt {
                items.append(
                    TransitionTimelineItem(
                        status: .enRoute,
                        timestamp: enRouteAt,
                        isCurrent: false,
                        tone: .normal
                    )
                )
            }

            if let startedAt = visit.startedAt {
                items.append(
                    TransitionTimelineItem(
                        status: .inProgress,
                        timestamp: startedAt,
                        isCurrent: false,
                        tone: .normal
                    )
                )
            }

            items.append(
                TransitionTimelineItem(
                    status: .cancelled,
                    timestamp: nil,
                    isCurrent: true,
                    tone: .cancelled
                )
            )

            return items
        }

        if visit.status == .upcoming {
            items.append(
                TransitionTimelineItem(
                    status: .upcoming,
                    timestamp: nil,
                    isCurrent: true,
                    tone: upcomingTimelineTone(for: visit)
                )
            )
        }

        items.append(
            TransitionTimelineItem(
                status: .enRoute,
                timestamp: visit.enRouteAt,
                isCurrent: visit.status == .enRoute,
                tone: visit.status == .enRoute ? .current : .normal
            )
        )

        items.append(
            TransitionTimelineItem(
                status: .inProgress,
                timestamp: visit.startedAt,
                isCurrent: visit.status == .inProgress,
                tone: visit.status == .inProgress ? .current : .normal
            )
        )

        items.append(
            TransitionTimelineItem(
                status: .completed,
                timestamp: visit.completedAt,
                isCurrent: visit.status == .completed,
                tone: visit.status == .completed ? .current : .normal
            )
        )

        return items
    }

    private func terminalStatusText(for visit: Visit) -> String {
        switch visit.status {
        case .completed:
            return "Visit completed."
        case .cancelled:
            return "Visit cancelled."
        case .upcoming, .enRoute, .inProgress, .unknown:
            return "No status changes available."
        }
    }

    private func upcomingTimelineTone(for visit: Visit, now: Date = Date()) -> TransitionTimelineTone {
        guard visit.status == .upcoming else {
            return .normal
        }

        if let scheduledEnd = visit.scheduledEnd, scheduledEnd < now {
            return .overdue
        }

        if let scheduledStart = visit.scheduledStart {
            if visit.scheduledEnd == nil, scheduledStart < now {
                return .overdue
            }

            if scheduledStart <= now || scheduledStart.timeIntervalSince(now) <= 30 * 60 {
                return .close
            }
        }

        return .current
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
            HStack {
                SectionTitle("Photos")
                
                Spacer()
                
                Menu {
                    Button {
                        requestCameraAccess()
                    } label: {
                        Label("Take Photo", systemImage: "camera")
                    }
                    
                    Button {
                        pickerSource = .library
                    } label: {
                        Label("Choose from Library", systemImage: "photo.on.rectangle")
                    }
                } label: {
                    Label("Add Photo", systemImage: "camera")
                }
                .menuStyle(.button)
                .buttonStyle(.bordered)
            }
            
            if visit.photos.isEmpty {
                Text("No photos yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 3)], spacing: 3) {
                    ForEach(visit.photos, id: \.persistentModelID) { photo in
                        VisitPhotoThumbnail(photo: photo)
                            .contextMenu {
                                Button("Delete", systemImage: "trash.fill", role: .destructive) {
                                    withAnimation{
                                        photo.modelContext?.delete(photo)
                                    }
                                }
                            }
                    }
                }
            }
        }
    }

    private func timeWindowText(for visit: Visit) -> String {
        guard let scheduledStart = visit.scheduledStart, let scheduledEnd = visit.scheduledEnd else {
            return "Time unavailable"
        }

        guard scheduledEnd >= scheduledStart else {
            return "Time unavailable"
        }

        let start = scheduledStart.formatted(date: .abbreviated, time: .shortened)
        let end = scheduledEnd.formatted(date: .omitted, time: .shortened)
        return "\(start) - \(end)"
    }

    private var photoSaveErrorBinding: Binding<Bool> {
        Binding(
            get: { photoErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    photoErrorMessage = nil
                }
            }
        )
    }

    private func requestCameraAccess() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            isShowingCameraSettingsAlert = true
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            pickerSource = .camera
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { isGranted in
                Task { @MainActor in
                    if isGranted {
                        pickerSource = .camera
                    } else {
                        isShowingCameraSettingsAlert = true
                    }
                }
            }
        case .denied, .restricted:
            isShowingCameraSettingsAlert = true
        @unknown default:
            isShowingCameraSettingsAlert = true
        }
    }

    private func savePhoto(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.85) else {
            photoErrorMessage = "The selected photo could not be saved."
            return
        }
        self.visit.photos.append(Photo(data: data, visit: visit))
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(url)
    }
}

private struct VisitMapSection: View {
    let visit: Visit

    @State private var isGeocoding = false
    @State private var geocodingFailed = false

    private var coordinate: CLLocationCoordinate2D? {
        guard let latitude = visit.latitude, let longitude = visit.longitude else {
            return nil
        }

        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let coordinate {
                Map(initialPosition: .region(region(centeredAt: coordinate))) {
                    Marker(visit.displayAddress, coordinate: coordinate)
                }
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else if isGeocoding {
                ProgressView("Finding address")
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if geocodingFailed {
                ContentUnavailableView(
                    "Location Unavailable",
                    systemImage: "map",
                    description: Text("The address could not be found.")
                )
                .frame(minHeight: 160)
            }
        }
        .task(id: visit.address) {
            await geocodeIfNeeded()
        }
    }

    private func region(centeredAt coordinate: CLLocationCoordinate2D) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        )
    }

    @MainActor
    private func geocodeIfNeeded() async {
        guard coordinate == nil, !isGeocoding else {
            return
        }

        isGeocoding = true
        geocodingFailed = false
        defer { isGeocoding = false }

        do {
            geocodingFailed = try await !visit.geocodeIfNeeded()
        } catch {
            geocodingFailed = true
        }
    }
}

private enum PhotoPickerSource: Identifiable {
    case camera
    case library

    var id: String {
        switch self {
        case .camera:
            return "camera"
        case .library:
            return "library"
        }
    }

    var sourceType: UIImagePickerController.SourceType {
        switch self {
        case .camera:
            return .camera
        case .library:
            return .photoLibrary
        }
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

private struct TransitionTimelineItem {
    let status: VisitStatus
    let timestamp: Date?
    let isCurrent: Bool
    let tone: TransitionTimelineTone
}

private enum TransitionTimelineTone {
    case normal
    case current
    case close
    case overdue
    case cancelled
}

private struct TransitionTimelineRow: View {
    let item: TransitionTimelineItem
    let isFirst: Bool
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            timelineMarker
                .frame(width: 24, height: 64)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.status.displayName)
                    .font(.subheadline.weight(.semibold))

                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 12)

            Spacer()
        }
        .padding(.horizontal, 12)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var timelineMarker: some View {
        ZStack {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(lineColor)
                    .frame(width: 2)
                    .opacity(isFirst ? 0 : 1)

                Rectangle()
                    .fill(lineColor)
                    .frame(width: 2)
                    .opacity(isLast ? 0 : 1)
            }
            .frame(maxHeight: .infinity)

            Circle()
                .fill(markerFill)
                .frame(width: 16, height: 16)
                .overlay {
                    Circle()
                        .stroke(markerStroke, lineWidth: item.tone == .normal ? 2 : 3)
                }
                .overlay {
                    if item.showsCompletedCheckmark {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
        }
    }

    private var markerFill: Color {
        switch item.tone {
        case .current:
            return .green
        case .close:
            return .yellow
        case .overdue:
            return .red
        case .cancelled:
            return .red
        case .normal:
            guard item.timestamp != nil else {
                return Color(.systemBackground)
            }
            return .secondary
        }
    }

    private var markerStroke: Color {
        switch item.tone {
        case .current:
            return .green
        case .close:
            return .yellow
        case .overdue:
            return .red
        case .cancelled:
            return .red
        case .normal:
            return .secondary
        }
    }

    private var lineColor: Color {
        Color.secondary.opacity(0.25)
    }

    private var subtitle: String? {
        if let timestamp = item.timestamp {
            return timestamp.formatted(date: .abbreviated, time: .shortened)
        }

        switch item.tone {
        case .close:
            return "Starting soon"
        case .overdue:
            return "Overdue"
        default:
            return nil
        }
    }

    private var backgroundColor: Color {
        switch item.tone {
        case .current:
            return Color.green.opacity(0.1)
        case .close:
            return Color.yellow.opacity(0.16)
        case .overdue:
            return Color.red.opacity(0.1)
        case .cancelled:
            return Color.red.opacity(0.1)
        case .normal:
            return .clear
        }
    }
}

private extension TransitionTimelineItem {
    var showsCompletedCheckmark: Bool {
        status == .completed && (timestamp != nil || isCurrent)
    }
}

private struct VisitPhotoThumbnail: View {
    let photo: Photo

    var body: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.08))
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                thumbnailContent
            }
            .clipped()
            .accessibilityLabel("Visit photo")
            
    }

    @ViewBuilder
    private var thumbnailContent: some View {
        GeometryReader { proxy in
            if let image = photo.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "photo")
                        .font(.title2)
                    Text("Photo unavailable")
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
    }
}

#Preview {
    let visit = Visit(id: "v_001",
                      petType: "Cat",
                      ownerName: "Ben",
                      address: "123 Main Street, Cupertino",
                      status: .enRoute,
                      notes: "Bites")
    
    VisitDetailView(visit: visit)
}
