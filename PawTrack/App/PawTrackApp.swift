import SwiftUI
import SwiftData

@main
struct PawTrackApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Visit.self, Photo.self])
    }
}

struct ContentView: View {
    @State private var visitListViewModel = VisitListViewModel()

    var body: some View {
        TabView {
            VisitListView(viewModel: visitListViewModel)
                .tabItem {
                    Label("Visits", systemImage: "list.clipboard")
                }

            Text("Settings")
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
    }
}
