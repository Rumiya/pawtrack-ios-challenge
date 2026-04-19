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
            return visitsScheduledForToday(visits)
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }

    private func visitsScheduledForToday(_ visits: [Visit], calendar: Calendar = .current) -> [Visit] {
        let today = Date()

        return visits.map { visit in
            guard let scheduledWindow = visit.scheduledWindow else {
                return visit
            }

            var updatedVisit = visit
            updatedVisit.scheduledWindow = ScheduledWindow(
                start: dateOnToday(from: scheduledWindow.start, today: today, calendar: calendar),
                end: dateOnToday(from: scheduledWindow.end, today: today, calendar: calendar)
            )
            return updatedVisit
        }
    }

    private func dateOnToday(from date: Date, today: Date, calendar: Calendar) -> Date {
        let timeComponents = calendar.dateComponents([.hour, .minute, .second], from: date)
        var todayComponents = calendar.dateComponents([.year, .month, .day], from: today)
        todayComponents.hour = timeComponents.hour
        todayComponents.minute = timeComponents.minute
        todayComponents.second = timeComponents.second

        return calendar.date(from: todayComponents) ?? date
    }
}
