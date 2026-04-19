import SwiftUI

@main
struct PawTrackApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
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
