import SwiftUI

struct ContentView: View {
    @State private var speechManager = SpeechManager()

    var body: some View {
        TranscriptListView(speechManager: speechManager)
    }
}

#Preview {
    ContentView()
}
