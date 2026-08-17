import SwiftUI
import SwiftData

struct PaymentsView: View {
    @Query(sort: \TuitionPayment.date, order: .reverse) private var payments: [TuitionPayment]

    private var totalCollection: Double {
        payments.filter { $0.monthLabel == DateFormatter.monthFormatter.string(from: .now) }.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTokens.Spacing.xl) {
                        VStack(alignment: .leading, spacing: AppTokens.Spacing.xs) {
                            Text("This month")
                                .font(AppTokens.captionFont)
                                .foregroundStyle(AppTokens.textSecondary)
                            Text(totalCollection, format: .currency(code: "BDT").precision(.fractionLength(0)))
                                .font(AppTokens.displayFont)
                                .monospacedDigit()
                                .foregroundStyle(AppTokens.accent)
                            Text("from \(payments.count) recorded payments")
                                .font(AppTokens.captionFont)
                                .foregroundStyle(AppTokens.textSecondary)
                        }
                        .appCard()
                        .background(RoundedRectangle(cornerRadius: AppTokens.cardRadius).fill(AppTokens.surfaceTinted))

                        Text("Activity")
                            .font(AppTokens.headlineFont)
                            .foregroundStyle(AppTokens.textPrimary)
                        VStack(spacing: AppTokens.Spacing.xs) {
                            ForEach(payments) { payment in
                                PaymentRow(payment: payment)
                            }
                        }
                        .appCard()
                    }
                    .padding(.horizontal, AppTokens.Spacing.screenMargin)
                    .padding(.top, AppTokens.Spacing.md)
                    .padding(.bottom, AppTokens.Spacing.huge)
                }
            }
            .navigationTitle("Payments")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

#Preview {
    PaymentsView()
        .modelContainer(PreviewData.container)
}
