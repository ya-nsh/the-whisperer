import Foundation
import ScreenCaptureKit
import AVFAudio

/// Service for capturing system audio using ScreenCaptureKit
final class SystemAudioCaptureService: NSObject {
    private var stream: SCStream?
    private var streamOutput: AudioStreamOutput?
    private let logger = Logger.shared
    
    /// Callback for receiving audio buffers
    var onAudioBuffer: ((AVAudioPCMBuffer, AVAudioTime) -> Void)?
    
    // Target format: 16kHz mono
    private let targetSampleRate: Double = 16000
    
    override init() {
        super.init()
    }
    
    // MARK: - Public Methods
    
    func start() async throws {
        logger.log("Starting system audio capture")
        
        // Get available content
        let content = try await SCShareableContent.current
        
        // We want to capture all system audio
        // Create a filter that captures the entire display (required for audio)
        guard let display = content.displays.first else {
            throw SystemAudioError.noDisplayFound
        }
        
        // Create content filter for audio-only capture
        let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])
        
        // Configure stream for audio only
        let config = SCStreamConfiguration()
        config.capturesAudio = true
        config.excludesCurrentProcessAudio = false
        config.sampleRate = Int(targetSampleRate)
        config.channelCount = 1
        
        // Disable video capture to save resources
        config.width = 1
        config.height = 1
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1) // 1 fps minimum
        
        // Create stream
        let stream = SCStream(filter: filter, configuration: config, delegate: nil)
        self.stream = stream
        
        // Create and add output
        let output = AudioStreamOutput(onBuffer: { [weak self] buffer, time in
            self?.onAudioBuffer?(buffer, time)
        })
        streamOutput = output
        
        try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: .global(qos: .userInitiated))
        
        // Start capturing
        try await stream.startCapture()
        logger.log("System audio capture started")
    }
    
    func stop() async {
        logger.log("Stopping system audio capture")
        
        if let stream = stream {
            try? await stream.stopCapture()
        }
        stream = nil
        streamOutput = nil
        
        logger.log("System audio capture stopped")
    }
    
    // MARK: - Errors
    
    enum SystemAudioError: LocalizedError {
        case noDisplayFound
        case captureNotSupported
        
        var errorDescription: String? {
            switch self {
            case .noDisplayFound:
                return "No display found for audio capture"
            case .captureNotSupported:
                return "System audio capture is not supported on this device"
            }
        }
    }
}

// MARK: - Stream Output Handler

private class AudioStreamOutput: NSObject, SCStreamOutput {
    private let onBuffer: (AVAudioPCMBuffer, AVAudioTime) -> Void
    private let logger = Logger.shared
    
    init(onBuffer: @escaping (AVAudioPCMBuffer, AVAudioTime) -> Void) {
        self.onBuffer = onBuffer
        super.init()
    }
    
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        
        // Convert CMSampleBuffer to AVAudioPCMBuffer
        guard let buffer = createPCMBuffer(from: sampleBuffer) else {
            return
        }
        
        let time = AVAudioTime(sampleTime: 0, atRate: buffer.format.sampleRate)
        onBuffer(buffer, time)
    }
    
    private func createPCMBuffer(from sampleBuffer: CMSampleBuffer) -> AVAudioPCMBuffer? {
        guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription) else {
            return nil
        }
        
        guard let format = AVAudioFormat(streamDescription: asbd) else {
            return nil
        }
        
        let frameCount = CMSampleBufferGetNumSamples(sampleBuffer)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(frameCount)
        
        // Copy audio data
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else {
            return nil
        }
        
        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        CMBlockBufferGetDataPointer(blockBuffer, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &dataPointer)
        
        guard let data = dataPointer, let floatChannelData = buffer.floatChannelData else {
            return nil
        }
        
        // Copy data to buffer
        memcpy(floatChannelData[0], data, length)
        
        return buffer
    }
}
