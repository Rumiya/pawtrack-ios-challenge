//
//  DataLoader.swift
//  PawTrack
//
//  Created by Rumiya Murtazina on 4/19/26.
//

import Foundation
import SwiftData

@MainActor
@Observable
final class DataLoader {
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?

    @ObservationIgnored private let networkClient: NetworkClient
    @ObservationIgnored private let modelContext: ModelContext

    init(
        modelContainer: ModelContainer,
        networkClient: NetworkClient = MockNetworkClient()
    ) {
        self.networkClient = networkClient
        self.modelContext = ModelContext(modelContainer)
    }

    /// Fetches the current server state and mirrors it into SwiftData with one save.
    ///
    /// DataLoader is the app's import boundary. Views trigger reloads and observe
    /// loading/error state through the environment, while the loader owns the
    /// ModelContext used for network-driven store updates. Future upload support
    /// should live here too, likely by reading SwiftData persistent history and
    /// sending local mutations back through the network layer.
    func reload() async {
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            hasLoaded = true
        }

        do {
            let fetchedVisits = try await networkClient.fetchVisits()
            try sync(fetchedVisits)
        } catch {
            errorMessage = message(for: error)
        }
    }

    func loadIfNeeded() async {
        guard !hasLoaded else {
            return
        }

        await reload()
    }

    private func sync(_ fetchedVisits: [Visit]) throws {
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
