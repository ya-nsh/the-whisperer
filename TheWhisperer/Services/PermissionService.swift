import AVFoundation
import ScreenCaptureKit

/// Service for checking and requesting permissions needed for recording
final class PermissionService {
    static let shared = PermissionService()
    
    private init() {}
    
    // MARK: - Permission Status
    
    enum PermissionStatus {
        case authorized
        case denied
        case notDetermined
    }
    
    /// Check microphone permission status
    var microphoneStatus: PermissionStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return .authorized
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }
    
    /// Check screen recording permission status
    /// Note: There's no direct API to check screen recording permission,
    /// we can only check if we can actually capture
    var screenRecordingStatus: PermissionStatus {
        // CGPreflightScreenCaptureAccess returns true if permission is granted
        if CGPreflightScreenCaptureAccess() {
            return .authorized
        }
        // We can't distinguish between denied and notDetermined without trying
        return .notDetermined
    }
    
    // MARK: - Request Permissions
    
    /// Request microphone permission
    func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }
    
    /// Request screen recording permission
    /// This will show the system prompt to add the app to Screen Recording
    func requestScreenRecordingPermission() async -> Bool {
        // This triggers the permission dialog if not already granted
        let result = CGRequestScreenCaptureAccess()
        return result
    }
    
    /// Check and request all required permissions
    func ensureAllPermissions() async throws {
        let logger = Logger.shared
        
        // Check microphone
        if microphoneStatus != .authorized {
            logger.log("Requesting microphone permission")
            let granted = await requestMicrophonePermission()
            if !granted {
                throw PermissionError.microphoneDenied
            }
        }
        
        // Check screen recording
        if screenRecordingStatus != .authorized {
            logger.log("Requesting screen recording permission")
            let granted = await requestScreenRecordingPermission()
            if !granted {
                throw PermissionError.screenRecordingDenied
            }
        }
        
        logger.log("All permissions granted")
    }
    
    // MARK: - Errors
    
    enum PermissionError: LocalizedError {
        case microphoneDenied
        case screenRecordingDenied
        
        var errorDescription: String? {
            switch self {
            case .microphoneDenied:
                return "Microphone access denied. Please enable in System Settings > Privacy & Security > Microphone."
            case .screenRecordingDenied:
                return "Screen Recording access denied. Please enable in System Settings > Privacy & Security > Screen Recording."
            }
        }
    }
}
