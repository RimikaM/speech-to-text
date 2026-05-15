import SwiftUI
import SwiftData

struct TranscriptListView: View {
    @Query(sort: \Transcript.updatedAt, order: .reverse) private var transcripts: [Transcript]
    @Environment(\.modelContext) private var modelContext
    let speechManager: SpeechManager

    @State private var showRecording = false
    @State private var selectedTranscript: Transcript?
    @State private var listViewModel = TranscriptListViewModel()

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationTitle("Voice Notes")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showRecording = true
                        } label: {
                            Image(systemName: "mic.fill")
                        }
                        .accessibilityLabel("New Recording")
                        .help("New Recording")
                    }
                }
                .sheet(isPresented: $showRecording) {
                    RecordingView(speechManager: speechManager)
                }
        } detail: {
            if let selected = selectedTranscript {
                TranscriptDetailView(transcript: selected) {
                    selectedTranscript = nil
                }
            } else {
                ContentUnavailableView(
                    "No Note Selected",
                    systemImage: "doc.text",
                    description: Text("Select a note or tap the mic to record a new one.")
                )
            }
        }
    }

    // MARK: - Sidebar

    @ViewBuilder
    private var sidebarContent: some View {
        if transcripts.isEmpty {
            ContentUnavailableView(
                "No Notes Yet",
                systemImage: "mic.circle",
                description: Text("Tap the mic button to record your first voice note.")
            )
        } else {
            List(selection: $selectedTranscript) {
                ForEach(transcripts) { transcript in
                    NavigationLink(value: transcript) {
                        TranscriptRowView(transcript: transcript)
                    }
                }
                .onDelete { offsets in
                    if let selected = selectedTranscript,
                       offsets.map({ transcripts[$0] }).contains(where: { $0.id == selected.id }) {
                        selectedTranscript = nil
                    }
                    listViewModel.delete(transcripts, at: offsets, in: modelContext)
                }
            }
        }
    }
}

// MARK: - Row

private struct TranscriptRowView: View {
    let transcript: Transcript

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(transcript.title)
                .font(.headline)
                .lineLimit(1)
            Text(transcript.body)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            HStack(spacing: 6) {
                Text(transcript.updatedAt.formatted(date: .abbreviated, time: .shortened))
                if transcript.duration > 0 {
                    Text("·")
                    Text(transcript.duration.formattedDuration)
                }
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        // Combine the three text elements into one VoiceOver announcement
        // instead of reading title, preview, and date as three separate items.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowAccessibilityLabel)
    }

    private var rowAccessibilityLabel: String {
        let date = transcript.updatedAt.formatted(date: .abbreviated, time: .shortened)
        let preview = transcript.body.trimmingCharacters(in: .whitespacesAndNewlines)
        let previewText = preview.isEmpty ? "No content" : String(preview.prefix(100))
        let durationText = transcript.duration > 0 ? ", \(transcript.duration.formattedDuration)" : ""
        return "\(transcript.title). \(previewText). Updated \(date)\(durationText)."
    }
}

private extension TimeInterval {
    var formattedDuration: String {
        let total = Int(self)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
}
