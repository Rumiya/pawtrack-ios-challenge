import Foundation

struct ScheduledWindow: Codable, Equatable {
    let start: Date
    let end: Date
}

enum VisitStatus: String, Codable, CaseIterable, Equatable {
    case upcoming
    case enRoute = "en_route"
    case inProgress = "in_progress"
    case completed
    case cancelled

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
        case .completed, .cancelled:
            return nil
        }
    }
}

struct Visit: Codable, Identifiable, Equatable {
    let id: String
    var petName: String?
    let petType: String
    let ownerName: String
    let address: String
    let scheduledWindow: ScheduledWindow?
    var status: VisitStatus
    let notes: String
    var photos: [String]
    let specialInstructions: String?
    var enRouteAt: Date?
    var startedAt: Date?
    var completedAt: Date?

    var displayPetName: String {
        petName?.isEmpty == false ? petName! : "Unknown pet"
    }

    var displayAddress: String {
        address.isEmpty ? "Address unavailable" : address
    }

    var canAdvanceStatus: Bool {
        status.nextStatus != nil
    }

    mutating func advanceStatus(at date: Date = Date()) {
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
        case .upcoming, .cancelled:
            break
        }
    }
}
