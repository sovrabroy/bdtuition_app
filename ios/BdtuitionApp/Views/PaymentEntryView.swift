import SwiftUI
import SwiftData

struct PaymentEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let students: [Student]
    @State private var selectedStudentID: PersistentIdentifier?
    @State private var amountText = ""
    @State private var note = ""

    init(students: [Student], initialStudent: Student? = nil) {
        self.students = students
        _selectedStudentID = State(initialValue: initialStudent?.persistentModelID ?? students.first?.persistentModelID)
        _amountText = State(initialValue: initialStudent.map { String(Int($0.monthlyFee)) } ?? "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTokens.background.ignoresSafeArea()
                Form {
                    Section("Student") {
                        Picker("Student", selection: $selectedStudentID) {
                            ForEach(students) { student in
                                Text(student.name).tag(Optional(student.persistentModelID))
                            }
                        }
                    }
                    Section("Payment") {
                        TextField("Amount", text: $amountText)
                            .keyboardType(.numberPad)
                        TextField("Note", text: $note)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Record payment")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button {
                    savePayment()
                } label: {
                    Text("Save payment")
                }
                .buttonStyle(PrimaryCTAStyle())
                .padding(.horizontal, AppTokens.Spacing.screenMargin)
                .padding(.vertical, AppTokens.Spacing.sm)
                .background(AppTokens.background)
            }
        }
    }

    private func savePayment() {
        guard let selectedStudent = students.first(where: { $0.persistentModelID == selectedStudentID }), let amount = Double(amountText), amount > 0 else { return }
        let payment = TuitionPayment(studentName: selectedStudent.name, amount: amount, monthLabel: DateFormatter.monthFormatter.string(from: .now), note: note)
        modelContext.insert(payment)
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    PaymentEntryView(students: [Student(name: "Aarav Rahman", subject: "Mathematics", grade: "Class 10", monthlyFee: 3000, classTime: "4:00 PM", nextClass: .now)])
}
