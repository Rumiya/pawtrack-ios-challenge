import Foundation
import Observation

// MARK: - View Model

@Observable
@MainActor
class VisitListViewModel {

    // MARK: - Properties

    private(set) var visits: [Visit] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    @ObservationIgnored private let networkClient: NetworkClient
    @ObservationIgnored private var timer: Timer?

    // MARK: - Init

    init(networkClient: NetworkClient = MockNetworkClient()) {
        self.networkClient = networkClient
    }

    // MARK: - Public Methods

    /// Fetches visits from the network.
    func fetchVisits() async {
        isLoading = true
        errorMessage = nil

        do {
            let fetchedVisits = try await networkClient.fetchVisits()
            visits = normalize(fetchedVisits)
        } catch {
            errorMessage = message(for: error)
        }

        isLoading = false
    }

    /// Refreshes visits for pull-to-refresh without changing the API expected by SwiftUI.
    func refreshVisits() async {
        await fetchVisits()
    }

    /// Returns the current value for a visit ID.
    func visit(withID id: Visit.ID) -> Visit? {
        visits.first { $0.id == id }
    }

    /// Advances a visit to its next sequential status and records the transition timestamp.
    @discardableResult
    func advanceStatus(for visitID: Visit.ID, at date: Date = Date()) -> Visit? {
        guard let index = visits.firstIndex(where: { $0.id == visitID }) else {
            return nil
        }

        visits[index].advanceStatus(at: date)
        return visits[index]
    }

    /// Associates a stored photo identifier with a visit.
    func addPhoto(_ photoIdentifier: String, to visitID: Visit.ID) {
        guard let index = visits.firstIndex(where: { $0.id == visitID }) else {
            return
        }

        visits[index].photos.append(photoIdentifier)
    }

    /// Starts polling for visit updates every 30 seconds.
    func startPolling() {
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task { @MainActor in
                await self.fetchVisits()
            }
        }
    }

    /// Stops the polling timer.
    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    /// Returns visits filtered by the given status.
    func visits(withStatus status: VisitStatus) -> [Visit] {
        return visits.filter { $0.status == status }
    }

    /// Returns visits scheduled for the given day.
    func visits(on date: Date, calendar: Calendar = .current) -> [Visit] {
        visits.filter { visit in
            guard let scheduledWindow = visit.scheduledWindow else {
                return false
            }

            return calendar.isDate(scheduledWindow.start, inSameDayAs: date)
        }
    }

    // MARK: - Private Methods

    private func normalize(_ fetchedVisits: [Visit]) -> [Visit] {
        var seenIDs = Set<Visit.ID>()

        return fetchedVisits
            .filter { visit in
                guard !seenIDs.contains(visit.id) else {
                    return false
                }

                seenIDs.insert(visit.id)
                return true
            }
            .sorted { lhs, rhs in
                switch (lhs.scheduledWindow?.start, rhs.scheduledWindow?.start) {
                case let (lhsStart?, rhsStart?):
                    return lhsStart < rhsStart
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                case (nil, nil):
                    return lhs.displayPetName < rhs.displayPetName
                }
            }
    }

    private func message(for error: Error) -> String {
        switch error {
        case NetworkError.fileNotFound:
            return "Visit data could not be found."
        case NetworkError.decodingFailed:
            return "Visit data could not be loaded."
        default:
            return "Something went wrong loading visits."
        }
    }
}
