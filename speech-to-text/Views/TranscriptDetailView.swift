import SwiftUI
import SwiftData

struct TranscriptDetailView: View {
    @Bindable var transcript: Transcript
    @Environment(\.modelContext) private var modelContext
    // Called after deletion so the parent can clear the selection
    var onDelete: () -> Void

    @State private var isEditingTitle = false
    @State private var editedTitle = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                titleField
                    .padding(.bottom, 4)

                Text(transcript.createdAt, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Created \(transcript.createdAt.formatted(date: .long, time: .omitted))")

                Divider()

                TextEditor(text: $transcript.body)
                    .font(.body)
                    .frame(minHeight: 300)
                    .scrollContentBackground(.hidden)
                    .onChange(of: transcript.body) { _, _ in
                        transcript.updatedAt = Date()
                        try? modelContext.save()
                    }
            }
            .padding()
        }
        .navigationTitle(transcript.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(
                    item: transcript.body,
                    subject: Text(transcript.title),
                    message: Text(transcript.body)
                )
                .accessibilityHint("Share or save this transcript to Notes, Mail, and more")
            }
            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    modelContext.delete(transcript)
                    try? modelContext.save()
                    onDelete()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .accessibilityHint("Permanently deletes this note")
            }
        }
    }

    // MARK: - Title field

    @ViewBuilder
    private var titleField: some View {
        if isEditingTitle {
            TextField("Title", text: $editedTitle)
                .font(.title2.bold())
                .onSubmit { commitTitle() }
        } else {
            HStack {
                Text(transcript.title)
                    .font(.title2.bold())
                Spacer()
                Button {
                    editedTitle = transcript.title
                    isEditingTitle = true
                } label: {
                    Image(systemName: "pencil")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rename note")
                .help("Rename")
            }
        }
    }

    private func commitTitle() {
        let trimmed = editedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        transcript.title = trimmed.isEmpty ? "Untitled" : trimmed
        transcript.updatedAt = Date()
        try? modelContext.save()
        isEditingTitle = false
    }
}
