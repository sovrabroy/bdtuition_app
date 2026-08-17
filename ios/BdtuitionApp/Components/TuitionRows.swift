import SwiftUI

struct ScheduleRow: View {
    let student: Student

    var body: some View {
        HStack(spacing: AppTokens.Spacing.sm) {
            Text(student.name.prefix(1))
                .font(AppTokens.headlineFont)
                .foregroundStyle(AppTokens.accent)
                .frame(width: 44, height: 44)
                .background(Circle().fill(AppTokens.accentWash))

            VStack(alignment: .leading, spacing: AppTokens.Spacing.xxs) {
                Text(student.name)
                    .font(AppTokens.headlineFont)
                    .foregroundStyle(AppTokens.textPrimary)
                    .lineLimit(2)
                Text("\(student.subject) · \(student.grade)")
                    .font(AppTokens.captionFont)
                    .foregroundStyle(AppTokens.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: AppTokens.Spacing.xxs) {
                Text(student.classTime)
                    .font(AppTokens.headlineFont)
                    .foregroundStyle(AppTokens.textPrimary)
                    .fixedSize()
                Text("Today")
                    .font(AppTokens.captionFont)
                    .foregroundStyle(AppTokens.success)
            }

            Image(systemName: "chevron.right")
                .font(AppTokens.captionFont)
                .foregroundStyle(AppTokens.textSecondary)
        }
        .padding(.vertical, AppTokens.Spacing.xs)
        .contentShape(Rectangle())
    }
}

struct PaymentRow: View {
    let payment: TuitionPayment

    var body: some View {
        HStack(spacing: AppTokens.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .font(AppTokens.headlineFont)
                .foregroundStyle(AppTokens.success)
                .frame(width: 44, height: 44)
                .background(Circle().fill(AppTokens.accentGhost))

            VStack(alignment: .leading, spacing: AppTokens.Spacing.xxs) {
                Text(payment.studentName)
                    .font(AppTokens.headlineFont)
                    .foregroundStyle(AppTokens.textPrimary)
                    .lineLimit(2)
                Text(payment.date.formatted(date: .abbreviated, time: .omitted))
                    .font(AppTokens.captionFont)
                    .foregroundStyle(AppTokens.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(payment.amount, format: .currency(code: "BDT").precision(.fractionLength(0)))
                .font(AppTokens.headlineFont)
                .monospacedDigit()
                .foregroundStyle(AppTokens.textPrimary)
                .fixedSize()
        }
        .padding(.vertical, AppTokens.Spacing.xs)
    }
}

#Preview {
    VStack {
        ScheduleRow(student: Student(name: "Aarav Rahman", subject: "Mathematics", grade: "Class 10", monthlyFee: 3000, classTime: "4:00 PM", nextClass: .now))
        PaymentRow(payment: TuitionPayment(studentName: "Aarav Rahman", amount: 3000, monthLabel: "July"))
    }
    .padding()
    .background(AppTokens.background)
}
