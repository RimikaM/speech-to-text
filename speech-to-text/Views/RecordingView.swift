import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let speechManager: SpeechManager

    // Created lazily on .task so we can pass the environment modelContext
    @State private var viewModel: RecordingViewModel?

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                transcriptArea
                recordButton
                permissionWarning
                errorLabel
                Spacer()
            }
            .padding()
            .navigationTitle("New Recording")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel?.stopAndDiscard()
                        dismiss()
                    }
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = RecordingViewModel(speechManager: speechManager)
                await viewModel?.onAppear()
            }
        }
    }

    // MARK: - Subviews

    private var transcriptArea: some View {
        ScrollView {
            Text(speechManager.liveTranscript.isEmpty
                 ? "Tap the mic button to start recording…"
                 : speechManager.liveTranscript)
                .font(.body)
                .foregroundStyle(speechManager.liveTranscript.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .animation(.easeInOut(duration: 0.2), value: speechManager.liveTranscript)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        // Tell VoiceOver the content changes while recording, and give it a
        // meaningful label so users know what this region is for.
        .accessibilityLabel(speechManager.liveTranscript.isEmpty
            ? "Transcript area. Tap the mic button to start recording."
            : "Live transcript: \(speechManager.liveTranscript)")
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var recordButton: some View {
        Button {
            Task {
                let stopped = await viewModel?.toggleRecording(saving: modelContext) ?? false
                if stopped {
                    dismiss()
                }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(speechManager.isRecording ? Color.red : Color.accentColor)
                    .frame(width: 80, height: 80)
                    .animation(.easeInOut(duration: 0.2), value: speechManager.isRecording)
                Image(systemName: speechManager.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(speechManager.isRecording ? "Stop recording" : "Start recording")
        .accessibilityHint(speechManager.isRecording
            ? "Double tap to stop and save your note"
            : "Double tap to begin transcribing your voice")
    }

    @ViewBuilder
    private var permissionWarning: some View {
        if viewModel?.permissionState == .denied {
            VStack(spacing: 8) {
                Image(systemName: "mic.slash.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text("Microphone or speech recognition access was denied.\nPlease grant access in Settings.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                #if os(iOS)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.callout)
                #endif
            }
            .padding()
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    @ViewBuilder
    private var errorLabel: some View {
        if let err = viewModel?.errorMessage {
            Text(err)
                .font(.caption)
                .foregroundStyle(.red)
                .multilineTextAlignment(.center)
        }
    }
}
