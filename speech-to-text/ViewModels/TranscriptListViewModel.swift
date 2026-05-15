import Foundation
import SwiftData
import Observation

// Provides mutation operations for the transcript list.
// The list itself is driven by @Query in the view, not stored here.
@Observable
@MainActor
final class TranscriptListViewModel {

    func delete(_ transcripts: [Transcript], at offsets: IndexSet, in context: ModelContext) {
        for index in offsets {
            context.delete(transcripts[index])
        }
        try? context.save()
    }

    func delete(_ transcript: Transcript, in context: ModelContext) {
        context.delete(transcript)
        try? context.save()
    }

    func rename(_ transcript: Transcript, to newTitle: String, in context: ModelContext) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        transcript.title = trimmed.isEmpty ? "Untitled" : trimmed
        transcript.updatedAt = Date()
        try? context.save()
    }
}
