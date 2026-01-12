import Foundation
import AVFAudio
import Accelerate

/// Service for capturing microphone audio using AVAudioEngine
final class MicrophoneCaptureService {
    private var audioEngine: AVAudioEngine?
    private var inputNode: AVAudioInputNode?
    private let logger = Logger.shared
    
    /// Callback for receiving audio buffers
    var onAudioBuffer: ((AVAudioPCMBuffer, AVAudioTime) -> Void)?
    
    /// Current input device name
    private(set) var currentDeviceName: String?
    
    // Target format: 16kHz mono
    private let targetSampleRate: Double = 16000
    private var converter: AVAudioConverter?
    
    init() {
        setupNotifications()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Public Methods
    
    func start() throws {
        logger.log("Starting microphone capture")
        
        let engine = AVAudioEngine()
        audioEngine = engine
        
        let input = engine.inputNode
        inputNode = input
        
        let inputFormat = input.outputFormat(forBus: 0)
        logger.log("Mic input format: \(inputFormat)")
        
        // Create converter for resampling to 16kHz mono
        let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 1,
            interleaved: false
        )!
        
        converter = AVAudioConverter(from: inputFormat, to: targetFormat)
        
        // Get current device name
        if let deviceID = getDefaultInputDeviceID() {
            currentDeviceName = getDeviceName(for: deviceID)
            logger.log("Using microphone: \(currentDeviceName ?? "Unknown")")
        }
        
        // Install tap on input node
        input.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, time in
            self?.processBuffer(buffer, time: time)
        }
        
        try engine.start()
        logger.log("Microphone capture started")
    }
    
    func stop() {
        logger.log("Stopping microphone capture")
        inputNode?.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        inputNode = nil
        converter = nil
        logger.log("Microphone capture stopped")
    }
    
    // MARK: - Private Methods
    
    private func processBuffer(_ buffer: AVAudioPCMBuffer, time: AVAudioTime) {
        guard let converter = converter else { return }
        
        // Calculate output frame capacity based on sample rate ratio
        let ratio = targetSampleRate / buffer.format.sampleRate
        let outputFrameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: converter.outputFormat,
            frameCapacity: outputFrameCapacity
        ) else { return }
        
        var error: NSError?
        var hasInput = true
        
        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            if hasInput {
                hasInput = false
                outStatus.pointee = .haveData
                return buffer
            } else {
                outStatus.pointee = .noDataNow
                return nil
            }
        }
        
        if let error = error {
            logger.log("Conversion error: \(error)", level: .error)
            return
        }
        
        onAudioBuffer?(outputBuffer, time)
    }
    
    private func setupNotifications() {
        // Monitor for audio device changes using Core Audio (macOS-specific)
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            DispatchQueue.main
        ) { [weak self] _, _ in
            self?.handleDeviceChange()
        }
    }
    
    private func handleDeviceChange() {
        logger.log("Audio input device changed", level: .info)
        
        // Update current device name
        if let deviceID = getDefaultInputDeviceID() {
            let newDeviceName = getDeviceName(for: deviceID)
            if newDeviceName != currentDeviceName {
                logger.log("Switched to microphone: \(newDeviceName ?? "Unknown")", level: .warning)
                currentDeviceName = newDeviceName
            }
        }
    }
    
    // MARK: - Device Helpers
    
    private func getDefaultInputDeviceID() -> AudioDeviceID? {
        var deviceID = AudioDeviceID()
        var propertySize = UInt32(MemoryLayout<AudioDeviceID>.size)
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &propertySize,
            &deviceID
        )
        
        return status == noErr ? deviceID : nil
    }
    
    private func getDeviceName(for deviceID: AudioDeviceID) -> String? {
        var propertySize = UInt32(MemoryLayout<CFString?>.size)
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceNameCFString,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        var name: Unmanaged<CFString>?
        let status = AudioObjectGetPropertyData(
            deviceID,
            &propertyAddress,
            0,
            nil,
            &propertySize,
            &name
        )
        
        guard status == noErr, let cfName = name?.takeUnretainedValue() else {
            return nil
        }
        return cfName as String
    }
}
