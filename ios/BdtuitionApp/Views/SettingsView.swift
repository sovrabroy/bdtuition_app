import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var students: [Student]
    @Query private var payments: [TuitionPayment]
    @AppStorage("remindersEnabled") private var remindersEnabled = true
    @State private var showingResetConfirmation = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTokens.background.ignoresSafeArea()
                Form {
                    Section("Tutor") {
                        LabeledContent("Teaching center", value: "BD Tuition")
                        LabeledContent("Active students", value: "\(students.count)")
                    }
                    Section("Preferences") {
                        Toggle("Class reminders", isOn: $remindersEnabled)
                    }
                    Section("Data") {
                        Button("Reset local demo data", role: .destructive) {
                            showingResetConfirmation = true
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Reset local data?", isPresented: $showingResetConfirmation, titleVisibility: .visible) {
                Button("Reset data", role: .destructive) {
                    resetData()
                }
            } message: {
                Text("This removes the local students and payment history. The demo data returns the next time the app launches.")
            }
        }
    }

    private func resetData() {
        students.forEach { modelContext.delete($0) }
        payments.forEach { modelContext.delete($0) }
        try? modelContext.save()
    }
}

#Preview {
    SettingsView()
        .modelContainer(PreviewData.container)
}
