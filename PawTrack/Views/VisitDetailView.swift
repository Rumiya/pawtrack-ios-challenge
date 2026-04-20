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
                    visit.advanceStatus()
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
            SectionTitle("Location")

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
