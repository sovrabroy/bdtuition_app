import Foundation
import SwiftData

@Model
final class Student {
    var name: String
    var subject: String
    var grade: String
    var monthlyFee: Double
    var classTime: String
    var nextClass: Date
    var isActive: Bool

    init(name: String, subject: String, grade: String, monthlyFee: Double, classTime: String, nextClass: Date, isActive: Bool = true) {
        self.name = name
        self.subject = subject
        self.grade = grade
        self.monthlyFee = monthlyFee
        self.classTime = classTime
        self.nextClass = nextClass
        self.isActive = isActive
    }
}

@Model
final class TuitionPayment {
    var studentName: String
    var amount: Double
    var date: Date
    var monthLabel: String
    var note: String

    init(studentName: String, amount: Double, date: Date = .now, monthLabel: String, note: String = "") {
        self.studentName = studentName
        self.amount = amount
        self.date = date
        self.monthLabel = monthLabel
        self.note = note
    }
}
