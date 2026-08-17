import SwiftUI
import SwiftData

struct TodayView: View {
    @Query(sort: \Student.nextClass) private var students: [Student]
    @Query(sort: \TuitionPayment.date, order: .reverse) private var payments: [TuitionPayment]
    @State private var showingPayment = false
    @State private var showingSettings = false

    private var monthlyCollection: Double {
        payments.filter { $0.monthLabel == DateFormatter.monthFormatter.string(from: .now) }.reduce(0) { $0 + $1.amount }
    }

    private var expectedCollection: Double {
        students.reduce(0) { $0 + $1.monthlyFee }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTokens.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: AppTokens.Spacing.xxl) {
                        dateLine
                        collectionHero
                        scheduleSection
                        recentSection
                    }
                    .padding(.horizontal, AppTokens.Spacing.screenMargin)
                    .padding(.top, AppTokens.Spacing.md)
                    .padding(.bottom, AppTokens.Spacing.huge)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .frame(width: 44, height: 44)
                    }
                }
            }
            .sheet(isPresented: $showingPayment) {
                PaymentEntryView(students: students)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
    }

    private var dateLine: some View {
        VStack(alignment: .leading, spacing: AppTokens.Spacing.xxs) {
            Text(Date.now.formatted(date: .complete, time: .omitted))
                .font(AppTokens.captionFont)
                .foregroundStyle(AppTokens.textSecondary)
            Text("Your teaching day")
                .font(AppTokens.titleFont)
                .foregroundStyle(AppTokens.textPrimary)
        }
    }

    private var collectionHero: some View {
        VStack(alignment: .leading, spacing: AppTokens.Spacing.xl) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: AppTokens.Spacing.xxs) {
                    Text("Collected this month")
                        .font(AppTokens.captionFont)
                        .foregroundStyle(AppTokens.onAccent.opacity(0.78))
                    Text(monthlyCollection, format: .currency(code: "BDT").precision(.fractionLength(0)))
                        .font(AppTokens.displayFont)
                        .monospacedDigit()
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(AppTokens.onAccent)
                    Text("of \(expectedCollection, format: .currency(code: "BDT").precision(.fractionLength(0))) expected")
                        .font(AppTokens.captionFont)
                        .foregroundStyle(AppTokens.onAccent.opacity(0.78))
                }
                Spacer(minLength: AppTokens.Spacing.md)
                Image(systemName: "banknote.fill")
                    .font(AppTokens.titleFont)
                    .foregroundStyle(AppTokens.onAccent.opacity(0.9))
                    .padding(AppTokens.Spacing.sm)
                    .background(Circle().fill(AppTokens.onAccent.opacity(0.16)))
            }

            ProgressView(value: monthlyCollection, total: max(expectedCollection, 1))
                .tint(AppTokens.onAccent)

            Button {
                showingPayment = true
            } label: {
                Label("Record a payment", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Capsule().fill(AppTokens.onAccent))
                    .foregroundStyle(AppTokens.accent)
            }
            .font(AppTokens.headlineFont)
        }
        .padding(AppTokens.Spacing.xl)
        .background(RoundedRectangle(cornerRadius: AppTokens.cardRadius).fill(AppTokens.heroGradient))
        .shadow(color: AppTokens.accent.opacity(0.25), radius: AppTokens.Spacing.md, y: AppTokens.Spacing.xs)
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: AppTokens.Spacing.md) {
            Text("Next classes")
                .font(AppTokens.headlineFont)
                .foregroundStyle(AppTokens.textPrimary)

            VStack(spacing: AppTokens.Spacing.xs) {
                ForEach(students.prefix(3)) { student in
                    NavigationLink(value: student) {
                        ScheduleRow(student: student)
                    }
                    .buttonStyle(.plain)
                }
            }
            .appCard()
        }
        .navigationDestination(for: Student.self) { student in
            StudentDetailView(student: student)
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: AppTokens.Spacing.md) {
            Text("Recent payments")
                .font(AppTokens.headlineFont)
                .foregroundStyle(AppTokens.textPrimary)

            VStack(spacing: AppTokens.Spacing.xs) {
                ForEach(payments.prefix(3)) { payment in
                    PaymentRow(payment: payment)
                }
            }
            .appCard()
        }
    }
}

#Preview {
    TodayView()
        .modelContainer(PreviewData.container)
}
