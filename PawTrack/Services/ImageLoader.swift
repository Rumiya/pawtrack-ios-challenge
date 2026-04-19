import UIKit

extension URLSession {
    static let imageLoading: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.urlCache = URLCache(
            memoryCapacity: 1_000_000,
            diskCapacity: 10_000_000
        )
        return URLSession(configuration: configuration)
    }()
}

/// Loads images from URLs for display in visit photo galleries.
final class ImageLoader {

    static let shared = ImageLoader()

    private let session: URLSession

    init(session: URLSession = .imageLoading) {
        self.session = session
    }

    /// Loads an image using URLCache-backed networking.
    func loadImage(from url: URL) async throws -> UIImage? {
        let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
        let (data, response) = try await session.data(for: request)

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }

        return UIImage(data: data)
    }

    /// Loads an image using URLCache-backed networking and calls completion on the main actor.
    func loadImage(
        from url: URL,
        completion: @escaping (Result<UIImage?, Error>) -> Void
    ) {
        Task {
            do {
                let image = try await loadImage(from: url)
                await MainActor.run {
                    completion(.success(image))
                }
            } catch {
                await MainActor.run {
                    completion(.failure(error))
                }
            }
        }
    }

    /// Clears cached network image responses.
    func clearCache() {
        session.configuration.urlCache?.removeAllCachedResponses()
    }
}
