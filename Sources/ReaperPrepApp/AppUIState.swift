import SwiftUI

@MainActor
final class AppUIState: ObservableObject {
    @Published var showSetup = false
    @Published var showHelp = false
    @Published var showTrackManager = false
}
