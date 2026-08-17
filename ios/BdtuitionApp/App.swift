import SwiftUI
import SwiftData

@main
struct BDTuitionApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Student.self, TuitionPayment.self])
    }
}
