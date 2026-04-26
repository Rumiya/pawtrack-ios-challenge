import Foundation
import CoreLocation
import SwiftData
import UIKit
import SwiftUI

enum VisitStatus: String, Codable, CaseIterable, Equatable, Sendable {
    case upcoming
    case enRoute = "en_route"
    case inProgress = "in_progress"
    case completed
    case cancelled
    case unknown

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        self = VisitStatus(rawValue: rawValue) ?? .unknown
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var displayName: String {
        switch self {
        case .upcoming:
            return "Upcoming"
        case .enRoute:
            return "En Route"
        case .inProgress:
            return "In Progress"
        case .completed:
            return "Completed"
        case .cancelled:
            return "Cancelled"
        case .unknown:
            return "Unknown"
        }
    }

    var nextStatus: VisitStatus? {
        switch self {
        case .upcoming:
            return .enRoute
        case .enRoute:
            return .inProgress
        case .inProgress:
            return .completed
        case .completed, .cancelled, .unknown:
            return nil
        }
    }
}

@Model
final class Photo {
    @Attribute(.externalStorage) var data: Data
    var visit: Visit
    var image: UIImage? {
        UIImage(data: data)
    }
    
    init(data: Data, visit: Visit) {
        self.data = data
        self.visit = visit
    }
}

@Model
final class Visit: Codable, Identifiable, Equatable {

    enum CodingKeys: String, CodingKey {
        case id
        case petName
        case petType
        case ownerName
        case address
        case scheduledWindow
        case status
        case notes
        case photos
        case specialInstructions
        case enRouteAt
        case startedAt
        case completedAt
    }

    @Attribute(.preserveValueOnDeletion)
    private(set) var id: String
    
    var petName: String?
    private(set) var petType: String
    private(set) var ownerName: String
    private(set) var address: String
    var latitude: Double?
    var longitude: Double?
    var scheduledStart: Date?
    var scheduledEnd: Date?
    var status: VisitStatus
    private(set) var notes: String
    @Relationship(deleteRule: .cascade, inverse: \Photo.visit) var photos: [Photo]
    private(set) var specialInstructions: String?
    var enRouteAt: Date?
    var startedAt: Date?
    var completedAt: Date?
    
    internal init(id: String,
                  petName: String? = nil,
                  petType: String,
                  ownerName: String,
                  address: String,
                  latitude: Double? = nil,
                  longitude: Double? = nil,
                  scheduledStart: Date? = nil,
                  scheduledEnd: Date? = nil,
                  status: VisitStatus,
                  notes: String,
                  specialInstructions: String? = nil,
                  enRouteAt: Date? = nil,
                  startedAt: Date? = nil,
                  completedAt: Date? = nil) {
        self.id = id
        self.petName = petName
        self.petType = petType
        self.ownerName = ownerName
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.scheduledStart = scheduledStart
        self.scheduledEnd = scheduledEnd
        self.status = status
        self.notes = notes
        self.photos = []
        self.specialInstructions = specialInstructions
        self.enRouteAt = enRouteAt
        self.startedAt = startedAt
        self.completedAt = completedAt
    }

    enum ScheduledWindowCodingKeys: String, CodingKey {
        case start
        case end
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(String.self, forKey: .id)
        petName = try container.decodeIfPresent(String.self, forKey: .petName)
        petType = try container.decode(String.self, forKey: .petType)
        ownerName = try container.decode(String.self, forKey: .ownerName)
        address = try container.decode(String.self, forKey: .address)
        latitude = nil
        longitude = nil
        do {
            let scheduledWindowContainer = try container.nestedContainer(keyedBy: ScheduledWindowCodingKeys.self, forKey: .scheduledWindow)
            scheduledStart = try scheduledWindowContainer.decodeIfPresent(Date.self, forKey: .start)
            scheduledEnd = try scheduledWindowContainer.decodeIfPresent(Date.self, forKey: .end)
        } catch DecodingError.valueNotFound, DecodingError.keyNotFound { }
        status = try container.decode(VisitStatus.self, forKey: .status)
        notes = try container.decode(String.self, forKey: .notes)
        // The sample JSON does not include fetchable image URLs.
        // Once available, the import process should download images and create Photo instances.
        // photos = try container.decodeIfPresent([String].self, forKey: .photos) ?? []
        photos = []
        specialInstructions = try container.decodeIfPresent(String.self, forKey: .specialInstructions)
        enRouteAt = try container.decodeIfPresent(Date.self, forKey: .enRouteAt)
        startedAt = try container.decodeIfPresent(Date.self, forKey: .startedAt)
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(petName, forKey: .petName)
        try container.encode(petType, forKey: .petType)
        try container.encode(ownerName, forKey: .ownerName)
        try container.encode(address, forKey: .address)
        if let scheduledStart, let scheduledEnd {
            var scheduledWindowContainer = container.nestedContainer(keyedBy: ScheduledWindowCodingKeys.self, forKey: .scheduledWindow)
            try scheduledWindowContainer.encode(scheduledStart, forKey: .start)
            try scheduledWindowContainer.encode(scheduledEnd, forKey: .end)
        }
        try container.encode(status, forKey: .status)
        try container.encode(notes, forKey: .notes)
        // In a production backend, this would require uploading image data to a server.
        // try container.encode(photos, forKey: .photos)
        try container.encodeIfPresent(specialInstructions, forKey: .specialInstructions)
        try container.encodeIfPresent(enRouteAt, forKey: .enRouteAt)
        try container.encodeIfPresent(startedAt, forKey: .startedAt)
        try container.encodeIfPresent(completedAt, forKey: .completedAt)
    }

    static func == (lhs: Visit, rhs: Visit) -> Bool {
        lhs.id == rhs.id
    }

    func update(from visit: Visit) {
        petName = visit.petName
        petType = visit.petType
        ownerName = visit.ownerName
        if address != visit.address {
            latitude = nil
            longitude = nil
        }
        address = visit.address
        scheduledStart = visit.scheduledStart
        scheduledEnd = visit.scheduledEnd
        status = visit.status
        notes = visit.notes
        photos = visit.photos
        specialInstructions = visit.specialInstructions
        enRouteAt = visit.enRouteAt
        startedAt = visit.startedAt
        completedAt = visit.completedAt
    }

    var displayPetName: String {
        petName?.isEmpty == false ? petName! : "Unknown pet"
    }
    
    var petSymbolName: String {
        switch self.petType {
        case "dog": "dog.fill"
        case "cat": "cat.fill"
        case "rabbit": "hare.fill"
        case "bird": "bird.fill"
        default: "pawprint.fill"
        }
    }

    var displayAddress: String {
        address.isEmpty ? "Address unavailable" : address
    }

    var hasUsableAddress: Bool {
        !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @MainActor
    func geocodeIfNeeded(using geocoder: CLGeocoder = CLGeocoder()) async throws -> Bool {
        guard latitude == nil || longitude == nil else {
            return true
        }

        guard hasUsableAddress else {
            return false
        }

        let placemarks = try await geocoder.geocodeAddressString(address)
        guard let location = placemarks.first?.location else {
            return false
        }

        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        try modelContext?.save()
        return true
    }

    var canAdvanceStatus: Bool {
        status.nextStatus != nil
    }

    func advanceStatus(at date: Date = Date()) {
        guard let nextStatus = status.nextStatus else {
            return
        }

        status = nextStatus

        switch nextStatus {
        case .enRoute:
            enRouteAt = date
        case .inProgress:
            startedAt = date
        case .completed:
            completedAt = date
        case .upcoming, .cancelled, .unknown:
            break
        }
    }
}
