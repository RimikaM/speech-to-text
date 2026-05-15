import Foundation
import Speech
import AVFoundation
import Observation

@Observable
@MainActor
final class SpeechManager {

    // MARK: - Public state (observed by ViewModels and Views)
    var liveTranscript: String = ""
    var isRecording: Bool = false
    var permissionState: PermissionState = .undetermined
    var errorMessage: String? = nil

    enum PermissionState {
        case undetermined, authorized, denied
    }

    enum RecordingError: LocalizedError {
        case recognizerUnavailable
        case requestCreationFailed

        var errorDescription: String? {
            switch self {
            case .recognizerUnavailable:
                return "Speech recognition is not available. Check your internet connection or try again later."
            case .requestCreationFailed:
                return "Could not start a speech recognition request."
            }
        }
    }

    // MARK: - Private internals
    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var isTapInstalled = false
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    // Tracks user intent so the callback doesn't restart after an explicit stop
    private var shouldContinueRecording = false
    private var accumulatedTranscript = ""
    private var recordingStartTime: Date?

    // Seconds elapsed since recording started, updated by the caller's UI timer if needed.
    var recordingDuration: TimeInterval {
        guard let start = recordingStartTime else { return 0 }
        return Date().timeIntervalSince(start)
    }

    // MARK: - Permissions

    func requestPermissions() async {
        // 1. Request speech recognition authorization
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }

        guard speechStatus == .authorized else {
            permissionState = .denied
            return
        }

        // 2. Request microphone access
        let micGranted: Bool
        #if os(iOS)
        micGranted = await AVAudioApplication.requestRecordPermission()
        #else
        micGranted = await AVCaptureDevice.requestAccess(for: .audio)
        #endif

        permissionState = micGranted ? .authorized : .denied
    }

    // MARK: - Recording

    func startRecording() throws {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw RecordingError.recognizerUnavailable
        }

        // Cancel any in-flight task and clean up
        recognitionTask?.cancel()
        recognitionTask = nil
        teardownAudioEngine()

        liveTranscript = ""
        accumulatedTranscript = ""
        errorMessage = nil
        shouldContinueRecording = true
        recordingStartTime = Date()

        // Configure audio session on iOS only
        #if os(iOS)
        try configureAudioSession()
        #endif

        // Tap the audio engine's input node using its native format.
        // Never hardcode a sample rate here — macOS hardware varies (44.1 kHz, 48 kHz, etc.)
        // The tap closure reads self?.recognitionRequest at call time, so reassigning
        // recognitionRequest on restart automatically redirects future buffers.
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }
        isTapInstalled = true

        audioEngine.prepare()
        try audioEngine.start()

        startNewRecognitionTask(recognizer: recognizer)
        isRecording = true
    }

    @discardableResult
    func stopRecording() -> (text: String, duration: TimeInterval) {
        // Must be set first — prevents the task callback from triggering a restart
        shouldContinueRecording = false
        let finalText = liveTranscript
        let finalDuration = recordingDuration
        recordingStartTime = nil
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        teardownAudioEngine()
        isRecording = false
        return (finalText, finalDuration)
    }

    // MARK: - Private helpers

    // Starts (or restarts) only the recognition task without touching the audio engine or tap.
    // Called from startRecording() and again each time a 60-second segment completes.
    private func startNewRecognitionTask(recognizer: SFSpeechRecognizer) {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if #available(iOS 16.0, macOS 13.0, *) {
            request.addsPunctuation = true
        }
        // Reassigning recognitionRequest redirects the tap's buffer feed to this new request
        recognitionRequest = request

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            // Update live transcript, prepending text from any prior completed segments
            if let result {
                let newText = result.bestTranscription.formattedString
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let sep = self.accumulatedTranscript.isEmpty ? "" : " "
                    self.liveTranscript = self.accumulatedTranscript + sep + newText
                }
            }

            // Task ended — either by timeout, final result, or error
            guard error != nil || result?.isFinal == true else { return }

            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.shouldContinueRecording,
                   let recognizer = self.speechRecognizer,
                   recognizer.isAvailable {
                    // Seamlessly restart: save current text and begin a new 60-second window
                    self.accumulatedTranscript = self.liveTranscript
                    self.recognitionTask?.cancel()
                    self.recognitionTask = nil
                    self.startNewRecognitionTask(recognizer: recognizer)
                } else {
                    // User stopped recording or recognizer became unavailable
                    self.teardownAudioEngine()
                    self.isRecording = false
                }
            }
        }
    }

    private func teardownAudioEngine() {
        if isTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    #if os(iOS)
    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
    }
    #endif
}
