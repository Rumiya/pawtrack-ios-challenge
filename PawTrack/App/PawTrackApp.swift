import SwiftUI
import SwiftData

@main
struct PawTrackApp: App {
    private let modelContainer: ModelContainer
    @State private var dataLoader: DataLoader

    init() {
        let modelContainer = try! ModelContainer(for: Visit.self, Photo.self)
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
