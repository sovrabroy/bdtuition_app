import SwiftUI
import SwiftData

struct StudentDetailView: View {
    let student: Student
    @Query(sort: \TuitionPayment.date, order: .reverse) private var payments: [TuitionPayment]
    @State private var showingPayment = false

    private var studentPayments: [TuitionPayment] {
        payments.filter { $0.studentName == student.name }
    }

    private var totalPaid: Double {
        studentPayments.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        ZStack {
            AppTokens.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: AppTokens.Spacing.xxl) {
                    profileHero
                    progressCard
                    paymentHistory
                }
                .padding(.horizontal, AppTokens.Spacing.screenMargin)
                .padding(.top, AppTokens.Spacing.md)
                .padding(.bottom, AppTokens.Spacing.huge)
            }
        }
        .navigationTitle("Student details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingPayment = true
                } label: {
                    Image(systemName: "plus")
                        .frame(width: 44, height: 44)
                }
            }
        }
        .sheet(isPresented: $showingPayment) {
            PaymentEntryView(students: [student], initialStudent: student)
        }
    }

    private var profileHero: some View {
        HStack(spacing: AppTokens.Spacing.md) {
            Text(student.name.prefix(1))
                .font(AppTokens.titleFont)
                .foregroundStyle(AppTokens.onAccent)
                .frame(width: 72, height: 72)
                .background(Circle().fill(AppTokens.accent))

            VStack(alignment: .leading, spacing: AppTokens.Spacing.xxs) {
                Text(student.name)
                    .font(AppTokens.titleFont)
                    .foregroundStyle(AppTokens.textPrimary)
                    .lineLimit(2)
                Text("\(student.subject) · \(student.grade)")
                    .font(AppTokens.bodyFont)
                    .foregroundStyle(AppTokens.textSecondary)
                Text("Class time · \(student.classTime)")
                    .font(AppTokens.captionFont)
                    .foregroundStyle(AppTokens.accent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: AppTokens.Spacing.md) {
            Text("This month")
                .font(AppTokens.headlineFont)
                .foregroundStyle(AppTokens.textPrimary)
            HStack(alignment: .lastTextBaseline) {
                Text(totalPaid, format: .currency(code: "BDT").precision(.fractionLength(0)))
                    .font(AppTokens.titleFont)
                    .monospacedDigit()
                    .foregroundStyle(AppTokens.accent)
                Text("paid")
                    .font(AppTokens.captionFont)
                    .foregroundStyle(AppTokens.textSecondary)
                Spacer()
                Text(student.monthlyFee, format: .currency(code: "BDT").precision(.fractionLength(0)))
                    .font(AppTokens.headlineFont)
                    .foregroundStyle(AppTokens.textPrimary)
            }
            ProgressView(value: min(totalPaid, student.monthlyFee), total: student.monthlyFee)
                .tint(AppTokens.accent)
        }
        .appCard()
        .background(RoundedRectangle(cornerRadius: AppTokens.cardRadius).fill(AppTokens.surfaceTinted))
    }

    private var paymentHistory: some View {
        VStack(alignment: .leading, spacing: AppTokens.Spacing.md) {
            Text("Payment history")
                .font(AppTokens.headlineFont)
                .foregroundStyle(AppTokens.textPrimary)
            VStack(spacing: AppTokens.Spacing.xs) {
                if studentPayments.isEmpty {
                    Text("No payments recorded yet.")
                        .font(AppTokens.bodyFont)
                        .foregroundStyle(AppTokens.textSecondary)
                } else {
                    ForEach(studentPayments) { payment in
                        PaymentRow(payment: payment)
                    }
                }
            }
            .appCard()
        }
    }
}

#Preview {
    NavigationStack {
        StudentDetailView(student: Student(name: "Aarav Rahman", subject: "Mathematics", grade: "Class 10", monthlyFee: 3000, classTime: "4:00 PM", nextClass: .now))
    }
    .modelContainer(PreviewData.container)
}
