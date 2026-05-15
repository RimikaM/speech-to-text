import Foundation
import SwiftData

@Model
final class Transcript {
    var id: UUID
    var title: String
    var body: String
    var duration: TimeInterval
    var createdAt: Date
    var updatedAt: Date

    init(title: String = "Untitled", body: String = "", duration: TimeInterval = 0) {
        self.id = UUID()
        self.title = title
        self.body = body
        self.duration = duration
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}
