import SwiftUI
import SwiftData

struct StudentsView: View {
    @Query(sort: \Student.name) private var students: [Student]

    var body: some View {
        NavigationStack {
            ZStack {
                AppTokens.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: AppTokens.Spacing.xl) {
                        featuredStudent
                        Text("Roster")
                            .font(AppTokens.headlineFont)
                            .foregroundStyle(AppTokens.textPrimary)

                        VStack(spacing: AppTokens.Spacing.xs) {
                            ForEach(students.dropFirst()) { student in
                                NavigationLink(value: student) {
                                    StudentRosterRow(student: student)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .appCard()
                    }
                    .padding(.horizontal, AppTokens.Spacing.screenMargin)
                    .padding(.top, AppTokens.Spacing.md)
                    .padding(.bottom, AppTokens.Spacing.huge)
                }
            }
            .navigationTitle("Students")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: Student.self) { student in
                StudentDetailView(student: student)
            }
        }
    }

    private var featuredStudent: some View {
        Group {
            if let student = students.first {
                NavigationLink(value: student) {
                    HStack(spacing: AppTokens.Spacing.lg) {
                        Text(student.name.prefix(1))
                            .font(AppTokens.titleFont)
                            .foregroundStyle(AppTokens.onAccent)
                            .frame(width: 64, height: 64)
                            .background(Circle().fill(AppTokens.accent))

                        VStack(alignment: .leading, spacing: AppTokens.Spacing.xxs) {
                            Text(student.name)
                                .font(AppTokens.titleFont)
                                .foregroundStyle(AppTokens.textPrimary)
                                .lineLimit(2)
                            Text("\(student.subject) · \(student.grade)")
                                .font(AppTokens.captionFont)
                                .foregroundStyle(AppTokens.textSecondary)
                            Text("Class at \(student.classTime)")
                                .font(AppTokens.captionFont)
                                .foregroundStyle(AppTokens.accent)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .appCard()
                    .background(RoundedRectangle(cornerRadius: AppTokens.cardRadius).fill(AppTokens.surfaceTinted))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct StudentRosterRow: View {
    let student: Student

    var body: some View {
        HStack(spacing: AppTokens.Spacing.sm) {
            Image(systemName: "person.fill")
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

            Image(systemName: "chevron.right")
                .font(AppTokens.captionFont)
                .foregroundStyle(AppTokens.textSecondary)
        }
        .padding(.vertical, AppTokens.Spacing.xs)
        .contentShape(Rectangle())
    }
}

#Preview {
    StudentsView()
        .modelContainer(PreviewData.container)
}
