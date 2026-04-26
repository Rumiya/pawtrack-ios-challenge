import SwiftUI
import SwiftData

@main
struct PawTrackApp: App {
    private let modelContainer: ModelContainer
    @State private var dataLoader: DataLoader

    init() {
        let modelContainer = Self.makeModelContainer()
        self.modelContainer = modelContainer
        _dataLoader = State(initialValue: DataLoader(modelContainer: modelContainer))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(dataLoader)
        }
        .modelContainer(modelContainer)
    }

    private static func makeModelContainer(fileManager: FileManager = .default) -> ModelContainer {
        do {
            let storeURL = try storeURL(fileManager: fileManager)
            let configuration = ModelConfiguration(url: storeURL)
            return try ModelContainer(for: Visit.self, Photo.self, configurations: configuration)
        } catch {
            do {
                let storeURL = try storeURL(fileManager: fileManager)
                clearStore(at: storeURL, fileManager: fileManager)
                let configuration = ModelConfiguration(url: storeURL)
                return try ModelContainer(for: Visit.self, Photo.self, configurations: configuration)
            } catch {
                fatalError("Failed to create SwiftData container: \(error)")
            }
        }
    }

    private static func storeURL(fileManager: FileManager) throws -> URL {
        let applicationSupportURL = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        return applicationSupportURL.appendingPathComponent("PawTrack.store")
    }

    private static func clearStore(at storeURL: URL, fileManager: FileManager) {
        let storeURLs = [
            storeURL,
            URL(fileURLWithPath: storeURL.path + "-shm"),
            URL(fileURLWithPath: storeURL.path + "-wal")
        ]

        for url in storeURLs where fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
    }
}

struct ContentView: View {
    @Environment(DataLoader.self) private var dataLoader
    @State private var showingErrorMessage: Bool = false
    var body: some View {
        TabView {
            VisitListView()
                .tabItem {
                    Label("Visits", systemImage: "list.clipboard")
                }

            Text("Settings")
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }.onChange(of: dataLoader.errorMessage) { oldValue, newValue in
            showingErrorMessage = true
        }
        .alert("Failed to load data", isPresented: $showingErrorMessage) {
            Button("Try again") {
                Task { await dataLoader.reload() }
            }
            Button("Dismiss", role: .cancel) {
                showingErrorMessage = false
            }
        } message: {
            Text(dataLoader.errorMessage ?? "Unknown Error")
        }

    }
}
