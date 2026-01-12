import Foundation
import AVFAudio
import AudioToolbox

/// Service for writing audio buffers to WAV file on disk
final class AudioFileWriter {
    private var audioFile: ExtAudioFileRef?
    private let fileURL: URL
    private let format: AVAudioFormat
    private let logger = Logger.shared
    private let writeLock = NSLock()
    
    /// Total frames written to file
    private(set) var framesWritten: Int64 = 0
    
    /// Duration in seconds
    var duration: TimeInterval {
        Double(framesWritten) / format.sampleRate
    }
    
    init(fileURL: URL, format: AVAudioFormat) throws {
        self.fileURL = fileURL
        self.format = format
        
        try createAudioFile()
        logger.log("AudioFileWriter initialized: \(fileURL.path)")
    }
    
    deinit {
        close()
    }
    
    // MARK: - Public Methods
    
    /// Write audio buffer to file
    func write(_ buffer: AVAudioPCMBuffer) throws {
        writeLock.lock()
        defer { writeLock.unlock() }
        
        guard let audioFile = audioFile else {
            throw WriterError.fileNotOpen
        }
        
        let status = ExtAudioFileWrite(audioFile, buffer.frameLength, buffer.audioBufferList)
        
        if status != noErr {
            logger.log("Write error: \(status)", level: .error)
            throw WriterError.writeFailed(status)
        }
        
        framesWritten += Int64(buffer.frameLength)
    }
    
    /// Flush buffers to disk (important for crash safety)
    func flush() throws {
        writeLock.lock()
        defer { writeLock.unlock() }
        
        guard let audioFile = audioFile else { return }
        
        let status = ExtAudioFileWriteAsync(audioFile, 0, nil)
        if status != noErr {
            logger.log("Flush error: \(status)", level: .warning)
        }
    }
    
    /// Close the file
    func close() {
        writeLock.lock()
        defer { writeLock.unlock() }
        
        if let audioFile = audioFile {
            ExtAudioFileDispose(audioFile)
            self.audioFile = nil
            logger.log("AudioFileWriter closed. Duration: \(String(format: "%.1f", duration))s")
        }
    }
    
    // MARK: - Private Methods
    
    private func createAudioFile() throws {
        // Client format (what we're writing)
        var clientFormat = format.streamDescription.pointee
        
        // File format (WAV PCM 16-bit)
        var fileFormat = AudioStreamBasicDescription(
            mSampleRate: format.sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 2,
            mFramesPerPacket: 1,
            mBytesPerFrame: 2,
            mChannelsPerFrame: 1,
            mBitsPerChannel: 16,
            mReserved: 0
        )
        
        var audioFile: ExtAudioFileRef?
        
        let status = ExtAudioFileCreateWithURL(
            fileURL as CFURL,
            kAudioFileWAVEType,
            &fileFormat,
            nil,
            AudioFileFlags.eraseFile.rawValue,
            &audioFile
        )
        
        if status != noErr {
            logger.log("Failed to create audio file: \(status)", level: .error)
            throw WriterError.createFailed(status)
        }
        
        self.audioFile = audioFile
        
        // Set client format (Float32 -> Int16 conversion)
        let setStatus = ExtAudioFileSetProperty(
            audioFile!,
            kExtAudioFileProperty_ClientDataFormat,
            UInt32(MemoryLayout<AudioStreamBasicDescription>.size),
            &clientFormat
        )
        
        if setStatus != noErr {
            logger.log("Failed to set client format: \(setStatus)", level: .error)
            throw WriterError.configurationFailed(setStatus)
        }
    }
    
    // MARK: - Errors
    
    enum WriterError: LocalizedError {
        case fileNotOpen
        case createFailed(OSStatus)
        case writeFailed(OSStatus)
        case configurationFailed(OSStatus)
        
        var errorDescription: String? {
            switch self {
            case .fileNotOpen:
                return "Audio file is not open"
            case .createFailed(let status):
                return "Failed to create audio file (error \(status))"
            case .writeFailed(let status):
                return "Failed to write audio data (error \(status))"
            case .configurationFailed(let status):
                return "Failed to configure audio file (error \(status))"
            }
        }
    }
}
