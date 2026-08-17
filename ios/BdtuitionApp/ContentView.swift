import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        AppTabView()
            .task {
                DemoSeeder.seedIfNeeded(in: modelContext)
            }
            .preferredColorScheme(.light)
    }
}

#Preview {
    ContentView()
        .modelContainer(PreviewData.container)
}
