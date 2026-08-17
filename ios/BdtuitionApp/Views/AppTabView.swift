import SwiftUI

struct AppTabView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem {
                    Label("Today", systemImage: "sun.max.fill")
                }

            StudentsView()
                .tabItem {
                    Label("Students", systemImage: "person.2.fill")
                }

            PaymentsView()
                .tabItem {
                    Label("Payments", systemImage: "indianrupeesign.circle.fill")
                }
        }
        .tint(AppTokens.accent)
    }
}

#Preview {
    AppTabView()
        .modelContainer(PreviewData.container)
}
