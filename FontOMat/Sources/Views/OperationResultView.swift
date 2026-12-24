import SwiftUI

struct OperationResultView: View {
    let result: FontOperationResult
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: resultIcon)
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(resultColor)
                        Text(resultTitle)
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                        Text(summary)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .listRowBackground(Color.clear)
                }

                if !result.failures.isEmpty {
                    Section("Errors") {
                        ForEach(result.failures) { fileResult in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(fileResult.font.displayName)
                                    .font(.headline)
                                if case .failed(let message) = fileResult.outcome {
                                    Text(message)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if result.cancelledCount > 0 {
                    Section("Cancelled") {
                        Text("The system dialog was cancelled for \(result.cancelledCount) fonts. Nothing was changed for them.")
                    }
                }
            }
            .navigationTitle(result.kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var resultIcon: String {
        if result.isCompleteSuccess { return "checkmark.circle.fill" }
        if result.cancelledCount == result.files.count { return "xmark.circle.fill" }
        return "exclamationmark.triangle.fill"
    }

    private var resultColor: Color {
        if result.isCompleteSuccess { return .green }
        if result.cancelledCount == result.files.count { return .secondary }
        return .orange
    }

    private var resultTitle: String {
        if result.isCompleteSuccess { return String(localized: "Completed Successfully") }
        if result.cancelledCount == result.files.count { return String(localized: "Operation Cancelled") }
        return String(localized: "Partially Completed")
    }

    private var summary: String {
        String(localized: "\(result.succeededCount) of \(result.files.count) fonts succeeded · \(result.cancelledCount) cancelled · \(result.failures.count) failed")
    }
}
