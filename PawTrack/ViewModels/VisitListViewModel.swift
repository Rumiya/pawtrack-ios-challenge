import Foundation
import Observation
import SwiftData

// MARK: - View Model

@Observable
@MainActor
class VisitListViewModel {

    // MARK: - Properties

    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?

    @ObservationIgnored private let networkClient: NetworkClient
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var modelContainer: ModelContainer?

    // MARK: - Init

    init(networkClient: NetworkClient = MockNetworkClient()) {
        self.networkClient = networkClient
    }

    // MARK: - Public Methods

    /// Fetches visits from the network and mirrors them into SwiftData.
    func fetchVisits(modelContext: ModelContext) async {
        modelContainer = modelContext.container
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            hasLoaded = true
        }

        do {
            let fetchedVisits = try await networkClient.fetchVisits()
            let syncActor = VisitSyncActor(modelContainer: modelContext.container)
            try await syncActor.sync(fetchedVisits)
        } catch {
            errorMessage = message(for: error)
        }
    }

    /// Refreshes visits for pull-to-refresh without changing the API expected by SwiftUI.
    func refreshVisits(modelContext: ModelContext) async {
        await fetchVisits(modelContext: modelContext)
    }

    /// Advances a visit to its next sequential status and records the transition timestamp.
    @discardableResult
    func advanceStatus(
        for visitID: Visit.ID,
        at date: Date = Date(),
        modelContext: ModelContext? = nil
    ) -> Visit? {
        guard let modelContext else {
            return nil
        }

        do {
            guard let visit = try fetchVisit(withID: visitID, in: modelContext) else {
                return nil
            }

            visit.advanceStatus(at: date)
            try modelContext.save()
            return visit
        } catch {
            errorMessage = "Changes could not be saved."
            return nil
        }
    }

    /// Associates a stored photo identifier with a visit.
    func addPhoto(_ photoIdentifier: String, to visitID: Visit.ID, modelContext: ModelContext? = nil) {
        guard let modelContext else {
            return
        }

        do {
            guard let visit = try fetchVisit(withID: visitID, in: modelContext) else {
                return
            }

            visit.photos.append(photoIdentifier)
            try modelContext.save()
        } catch {
            errorMessage = "Changes could not be saved."
        }
    }

    /// Starts polling for visit updates every 30 seconds.
    func startPolling(modelContext: ModelContext) {
        modelContainer = modelContext.container
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task { @MainActor in
                guard let modelContainer = self.modelContainer else {
                    return
                }

                await self.fetchVisits(modelContainer: modelContainer)
            }
        }
    }

    /// Stops the polling timer.
    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Private Methods

    private func fetchVisits(modelContainer: ModelContainer) async {
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            hasLoaded = true
        }

        do {
            let fetchedVisits = try await networkClient.fetchVisits()
            let syncActor = VisitSyncActor(modelContainer: modelContainer)
            try await syncActor.sync(fetchedVisits)
        } catch {
            errorMessage = message(for: error)
        }
    }

    private func fetchVisit(withID id: Visit.ID, in modelContext: ModelContext) throws -> Visit? {
        var descriptor = FetchDescriptor<Visit>(
            predicate: #Predicate<Visit> { visit in
                visit.id == id
            }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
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

@ModelActor
actor VisitSyncActor {
    func sync(_ fetchedVisits: [Visit]) throws {
        let normalizedFetchedVisits = normalize(fetchedVisits)
        let fetchedIDs = Set(normalizedFetchedVisits.map(\.id))
        let storedVisits = try modelContext.fetch(FetchDescriptor<Visit>())
        var storedVisitsByID: [Visit.ID: Visit] = [:]

        for storedVisit in storedVisits {
            storedVisitsByID[storedVisit.id] = storedVisit
        }

        for fetchedVisit in normalizedFetchedVisits {
            if let storedVisit = storedVisitsByID[fetchedVisit.id] {
                storedVisit.update(from: fetchedVisit)
            } else {
                modelContext.insert(fetchedVisit)
            }
        }

        for storedVisit in storedVisits where !fetchedIDs.contains(storedVisit.id) {
            modelContext.delete(storedVisit)
        }

        try modelContext.save()
    }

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
                switch (lhs.scheduledStart, rhs.scheduledStart) {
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
}
