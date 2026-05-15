import Foundation
import SwiftData
import Observation

@Observable
@MainActor
final class RecordingViewModel {

    let speechManager: SpeechManager

    init(speechManager: SpeechManager) {
        self.speechManager = speechManager
    }

    // Forwarded state from SpeechManager (drives the UI)
    var isRecording: Bool { speechManager.isRecording }
    var liveTranscript: String { speechManager.liveTranscript }
    var permissionState: SpeechManager.PermissionState { speechManager.permissionState }
    var errorMessage: String? { speechManager.errorMessage }

    // Called when the recording sheet appears
    func onAppear() async {
        await speechManager.requestPermissions()
    }

    // Toggles recording on/off. When stopping, saves a note if there is transcript text.
    // Returns true if we just stopped (so the caller can dismiss the sheet).
    @discardableResult
    func toggleRecording(saving context: ModelContext) async -> Bool {
        if speechManager.isRecording {
            let result = speechManager.stopRecording()
            saveTranscript(text: result.text, duration: result.duration, in: context)
            return true
        } else {
            do {
                try speechManager.startRecording()
            } catch {
                // SpeechManager already sets errorMessage on the recognizer callback;
                // set it here for errors thrown synchronously from startRecording().
                speechManager.errorMessage = error.localizedDescription
            }
            return false
        }
    }

    // Stops without saving (used by the Cancel button)
    func stopAndDiscard() {
        if speechManager.isRecording {
            _ = speechManager.stopRecording()
        }
    }

    // MARK: - Private

    private func saveTranscript(text: String, duration: TimeInterval, in context: ModelContext) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let words = trimmed.split(separator: " ").prefix(6).joined(separator: " ")
        let title = words.isEmpty ? "Untitled" : String(words)

        let transcript = Transcript(title: title, body: trimmed, duration: duration)
        context.insert(transcript)
        try? context.save()
    }
}
