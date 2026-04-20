import Foundation

// MARK: - Protocol

protocol NetworkClient {
    func fetchVisits() async throws -> [Visit]
}

// MARK: - Errors

enum NetworkError: Error {
    case fileNotFound
    case decodingFailed(Error)
    case unknown(Error)
}

// MARK: - Mock Implementation

/// Reads visit data from bundled JSON files to simulate network responses.
/// Replace this with a real API client in production.
class MockNetworkClient: NetworkClient {

    func fetchVisits() async throws -> [Visit] {
        // Simulate network latency
        try await Task.sleep(nanoseconds: 500_000_000)

        guard let url = Bundle.main.url(forResource: "visits", withExtension: "json") else {
            throw NetworkError.fileNotFound
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let visits = try decoder.decode([Visit].self, from: data)
            return visitsShiftedRelativeToToday(visits)
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }

    private func visitsShiftedRelativeToToday(_ visits: [Visit], calendar: Calendar = .current) -> [Visit] {
        guard let oldestTimestamp = oldestTimestamp(in: visits),
              let dayShift = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: oldestTimestamp),
                to: calendar.startOfDay(for: Date())
              ).day else {
            return visits
        }

        return visits.map { visit in
            if let scheduledStart = visit.scheduledStart {
                visit.scheduledStart = shift(scheduledStart, byDays: dayShift, calendar: calendar)
            }

            if let scheduledEnd = visit.scheduledEnd {
                visit.scheduledEnd = shift(scheduledEnd, byDays: dayShift, calendar: calendar)
            }

            if let enRouteAt = visit.enRouteAt {
                visit.enRouteAt = shift(enRouteAt, byDays: dayShift, calendar: calendar)
            }

            if let startedAt = visit.startedAt {
                visit.startedAt = shift(startedAt, byDays: dayShift, calendar: calendar)
            }

            if let completedAt = visit.completedAt {
                visit.completedAt = shift(completedAt, byDays: dayShift, calendar: calendar)
            }

            return visit
        }
    }

    private func oldestTimestamp(in visits: [Visit]) -> Date? {
        visits
            .flatMap { visit in
                [
                    visit.scheduledStart,
                    visit.scheduledEnd,
                    visit.enRouteAt,
                    visit.startedAt,
                    visit.completedAt
                ].compactMap { $0 }
            }
            .min()
    }

    private func shift(_ date: Date, byDays dayShift: Int, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: dayShift, to: date) ?? date
    }
}
