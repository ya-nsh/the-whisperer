import Foundation
import AVFAudio

/// Artifact returned after a recording session completes
struct RecordingArtifact {
    let fileURL: URL
    let duration: TimeInterval
    let startTime: Date
    let endTime: Date
    let microphoneDevice: String?
}

/// Main service coordinating audio recording from mic + system
final class RecordingService {
    private let permissionService = PermissionService.shared
    private var microphoneService: MicrophoneCaptureService?
    private var systemAudioService: SystemAudioCaptureService?
    private var mixerService: AudioMixerService?
    private var fileWriter: AudioFileWriter?
    
    private let logger = Logger.shared
    private var recordingStartTime: Date?
    private var currentFileURL: URL?
    
    // Flush interval for crash safety
    private var flushTimer: Timer?
    private let flushInterval: TimeInterval = 5.0
    
    // MARK: - Public Methods
    
    func start() async throws {
        logger.log("RecordingService: Starting recording")
        
        // 1. Check permissions
        try await permissionService.ensureAllPermissions()
        
        // 2. Create output file
        let fileURL = createOutputFileURL()
        currentFileURL = fileURL
        
        // 3. Initialize services
        let mixer = AudioMixerService()
        mixerService = mixer
        
        let writer = try AudioFileWriter(fileURL: fileURL, format: mixer.outputFormat)
        fileWriter = writer
        
        // 4. Wire up audio pipeline
        mixer.onMixedBuffer = { [weak writer] buffer in
            try? writer?.write(buffer)
        }
        
        // 5. Start mic capture
        let mic = MicrophoneCaptureService()
        mic.onAudioBuffer = { [weak mixer] buffer, _ in
            mixer?.addMicrophoneBuffer(buffer)
        }
        microphoneService = mic
        try mic.start()
        
        // 6. Start system audio capture
        let system = SystemAudioCaptureService()
        system.onAudioBuffer = { [weak mixer] buffer, _ in
            mixer?.addSystemBuffer(buffer)
        }
        systemAudioService = system
        try await system.start()
        
        // 7. Start flush timer for crash safety
        startFlushTimer()
        
        recordingStartTime = Date()
        logger.log("RecordingService: Recording started -> \(fileURL.path)")
    }
    
    func stop() async throws -> RecordingArtifact {
        logger.log("RecordingService: Stopping recording")
        
        // Stop flush timer
        stopFlushTimer()
        
        // Stop capture services
        microphoneService?.stop()
        await systemAudioService?.stop()
        
        // Get final stats before closing
        let duration = fileWriter?.duration ?? 0
        let micDevice = microphoneService?.currentDeviceName
        
        // Close file writer
        fileWriter?.close()
        
        let endTime = Date()
        let startTime = recordingStartTime ?? endTime
        
        guard let fileURL = currentFileURL else {
            throw RecordingError.noFileCreated
        }
        
        // Reset state
        cleanup()
        
        logger.log("RecordingService: Recording saved. Duration: \(String(format: "%.1f", duration))s")
        
        return RecordingArtifact(
            fileURL: fileURL,
            duration: duration,
            startTime: startTime,
            endTime: endTime,
            microphoneDevice: micDevice
        )
    }
    
    // MARK: - Private Methods
    
    private func createOutputFileURL() -> URL {
        let tempDir = FileManager.default.temporaryDirectory
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd_HHmmss"
        let timestamp = dateFormatter.string(from: Date())
        
        return tempDir.appendingPathComponent("whisperer_\(timestamp).wav")
    }
    
    private func startFlushTimer() {
        flushTimer = Timer.scheduledTimer(withTimeInterval: flushInterval, repeats: true) { [weak self] _ in
            try? self?.fileWriter?.flush()
        }
    }
    
    private func stopFlushTimer() {
        flushTimer?.invalidate()
        flushTimer = nil
    }
    
    private func cleanup() {
        microphoneService = nil
        systemAudioService = nil
        mixerService = nil
        fileWriter = nil
        recordingStartTime = nil
        currentFileURL = nil
    }
    
    // MARK: - Errors
    
    enum RecordingError: LocalizedError {
        case noFileCreated
        case recordingInProgress
        
        var errorDescription: String? {
            switch self {
            case .noFileCreated:
                return "No recording file was created"
            case .recordingInProgress:
                return "A recording is already in progress"
            }
        }
    }
}
