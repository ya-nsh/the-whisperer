import Foundation
import Observation

/// Application state representing the current mode of the app
enum AppState: Equatable {
    case idle
    case recording(startTime: Date)
    case processing
    case error(String)
    
    var isRecording: Bool {
        if case .recording = self { return true }
        return false
    }
}

/// Observable controller managing application state
@Observable
final class AppStateController {
    private(set) var state: AppState = .idle
    private let logger = Logger.shared
    
    func transitionTo(_ newState: AppState) {
        let oldState = state
        state = newState
        logger.log("State transition: \(oldState) -> \(newState)")
    }
    
    func startRecording() {
        transitionTo(.recording(startTime: Date()))
    }
    
    func stopRecording() {
        transitionTo(.processing)
    }
    
    func finishProcessing() {
        transitionTo(.idle)
    }
    
    func setError(_ message: String) {
        transitionTo(.error(message))
    }
    
    func clearError() {
        transitionTo(.idle)
    }
    
    /// Returns elapsed time since recording started, or nil if not recording
    var elapsedTime: TimeInterval? {
        if case .recording(let startTime) = state {
            return Date().timeIntervalSince(startTime)
        }
        return nil
    }
}
