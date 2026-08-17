import Foundation
import SwiftData

@MainActor
enum DemoSeeder {
    static func seedIfNeeded(in context: ModelContext) {
        let studentDescriptor = FetchDescriptor<Student>()
        guard (try? context.fetchCount(studentDescriptor)) == 0 else { return }

        let calendar = Calendar.current
        let today = Date.now
        let students = [
            Student(name: "Aarav Rahman", subject: "Mathematics", grade: "Class 10", monthlyFee: 3000, classTime: "4:00 PM", nextClass: calendar.date(byAdding: .hour, value: 2, to: today) ?? today),
            Student(name: "Nusrat Jahan", subject: "English", grade: "Class 8", monthlyFee: 2500, classTime: "5:15 PM", nextClass: calendar.date(byAdding: .hour, value: 3, to: today) ?? today),
            Student(name: "Fahim Hasan", subject: "Physics", grade: "Class 11", monthlyFee: 3500, classTime: "6:30 PM", nextClass: calendar.date(byAdding: .day, value: 1, to: today) ?? today),
            Student(name: "Mahi Chowdhury", subject: "Science", grade: "Class 7", monthlyFee: 2200, classTime: "4:30 PM", nextClass: calendar.date(byAdding: .day, value: 1, to: today) ?? today),
            Student(name: "Samiul Karim", subject: "Chemistry", grade: "Class 12", monthlyFee: 3800, classTime: "7:00 PM", nextClass: calendar.date(byAdding: .day, value: 2, to: today) ?? today),
            Student(name: "Ishrat Noor", subject: "Bangla", grade: "Class 9", monthlyFee: 2400, classTime: "3:30 PM", nextClass: calendar.date(byAdding: .day, value: 2, to: today) ?? today)
        ]
        students.forEach { context.insert($0) }

        let currentMonth = DateFormatter.monthFormatter.string(from: today)
        let payments = [
            TuitionPayment(studentName: "Aarav Rahman", amount: 3000, date: today, monthLabel: currentMonth, note: "Monthly tuition"),
            TuitionPayment(studentName: "Nusrat Jahan", amount: 2500, date: calendar.date(byAdding: .day, value: -1, to: today) ?? today, monthLabel: currentMonth, note: "Paid by bKash"),
            TuitionPayment(studentName: "Fahim Hasan", amount: 3500, date: calendar.date(byAdding: .day, value: -3, to: today) ?? today, monthLabel: currentMonth, note: "Monthly tuition"),
            TuitionPayment(studentName: "Mahi Chowdhury", amount: 2200, date: calendar.date(byAdding: .day, value: -5, to: today) ?? today, monthLabel: currentMonth, note: "Paid by cash"),
            TuitionPayment(studentName: "Samiul Karim", amount: 3800, date: calendar.date(byAdding: .day, value: -8, to: today) ?? today, monthLabel: currentMonth, note: "Monthly tuition")
        ]
        payments.forEach { context.insert($0) }
        try? context.save()
    }
}

extension DateFormatter {
    static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter
    }()
}

@MainActor
enum PreviewData {
    static var container: ModelContainer = {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: Student.self, TuitionPayment.self, configurations: configuration)
        DemoSeeder.seedIfNeeded(in: container.mainContext)
        return container
    }()
}
