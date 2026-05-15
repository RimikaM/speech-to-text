import SwiftUI
import SwiftData

@main
struct speech_to_textApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Transcript.self)
    }
}
