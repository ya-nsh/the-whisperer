import Foundation
import AVFAudio
import Accelerate

/// Service for mixing microphone and system audio into a single stream
final class AudioMixerService {
    private let logger = Logger.shared
    
    /// Output format: 16kHz mono Float32
    let outputFormat: AVAudioFormat
    
    /// Callback for receiving mixed audio buffers
    var onMixedBuffer: ((AVAudioPCMBuffer) -> Void)?
    
    // Buffers for syncing audio streams
    private var micBuffer: [Float] = []
    private var systemBuffer: [Float] = []
    private let bufferLock = NSLock()
    
    // Mixing parameters
    private let mixChunkSize: Int = 1600 // 100ms at 16kHz
    private var micGain: Float = 1.0
    private var systemGain: Float = 0.8 // Slightly lower to avoid clipping
    
    init() {
        outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        )!
    }
    
    // MARK: - Public Methods
    
    /// Add microphone audio samples to the mixing buffer
    func addMicrophoneBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData else { return }
        
        let samples = Array(UnsafeBufferPointer(
            start: channelData[0],
            count: Int(buffer.frameLength)
        ))
        
        bufferLock.lock()
        micBuffer.append(contentsOf: samples)
        bufferLock.unlock()
        
        tryMix()
    }
    
    /// Add system audio samples to the mixing buffer
    func addSystemBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData else { return }
        
        let samples = Array(UnsafeBufferPointer(
            start: channelData[0],
            count: Int(buffer.frameLength)
        ))
        
        bufferLock.lock()
        systemBuffer.append(contentsOf: samples)
        bufferLock.unlock()
        
        tryMix()
    }
    
    /// Reset all buffers
    func reset() {
        bufferLock.lock()
        micBuffer.removeAll()
        systemBuffer.removeAll()
        bufferLock.unlock()
    }
    
    // MARK: - Private Methods
    
    private func tryMix() {
        bufferLock.lock()
        defer { bufferLock.unlock() }
        
        // Wait until we have enough samples from both sources
        while micBuffer.count >= mixChunkSize && systemBuffer.count >= mixChunkSize {
            // Extract chunks
            let micChunk = Array(micBuffer.prefix(mixChunkSize))
            let systemChunk = Array(systemBuffer.prefix(mixChunkSize))
            
            micBuffer.removeFirst(mixChunkSize)
            systemBuffer.removeFirst(mixChunkSize)
            
            // Mix the audio
            let mixed = mix(micChunk, systemChunk)
            
            // Create output buffer
            guard let outputBuffer = AVAudioPCMBuffer(
                pcmFormat: outputFormat,
                frameCapacity: AVAudioFrameCount(mixChunkSize)
            ) else { continue }
            
            outputBuffer.frameLength = AVAudioFrameCount(mixChunkSize)
            
            if let channelData = outputBuffer.floatChannelData {
                for i in 0..<mixChunkSize {
                    channelData[0][i] = mixed[i]
                }
            }
            
            // Deliver mixed buffer
            onMixedBuffer?(outputBuffer)
        }
        
        // Handle case where only mic audio is available (no system audio playing)
        // This ensures recording continues even when no system audio is present
        while micBuffer.count >= mixChunkSize && systemBuffer.isEmpty {
            let micChunk = Array(micBuffer.prefix(mixChunkSize))
            micBuffer.removeFirst(mixChunkSize)
            
            // Apply gain
            let processed = micChunk.map { $0 * micGain }
            
            guard let outputBuffer = AVAudioPCMBuffer(
                pcmFormat: outputFormat,
                frameCapacity: AVAudioFrameCount(mixChunkSize)
            ) else { continue }
            
            outputBuffer.frameLength = AVAudioFrameCount(mixChunkSize)
            
            if let channelData = outputBuffer.floatChannelData {
                for i in 0..<mixChunkSize {
                    channelData[0][i] = processed[i]
                }
            }
            
            onMixedBuffer?(outputBuffer)
        }
    }
    
    private func mix(_ mic: [Float], _ system: [Float]) -> [Float] {
        var result = [Float](repeating: 0, count: mic.count)
        
        // Apply gains and mix
        for i in 0..<mic.count {
            let micSample = mic[i] * micGain
            let systemSample = system[i] * systemGain
            
            // Simple additive mixing with soft clipping
            let mixed = micSample + systemSample
            result[i] = softClip(mixed)
        }
        
        return result
    }
    
    /// Soft clipping to prevent harsh distortion
    private func softClip(_ sample: Float) -> Float {
        if sample > 1.0 {
            return 1.0 - expf(-sample + 1.0)
        } else if sample < -1.0 {
            return -1.0 + expf(sample + 1.0)
        }
        return sample
    }
}
