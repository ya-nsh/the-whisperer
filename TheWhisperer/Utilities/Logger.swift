import Foundation
import os

/// Simple file-based logger for state transitions and debugging
final class Logger {
    static let shared = Logger()
    
    private let fileManager = FileManager.default
    private let logFileURL: URL
    private let dateFormatter: DateFormatter
    private let osLogger = os.Logger(subsystem: "com.thewhisperer", category: "main")
    
    private init() {
        // Create log directory
        let logsDir = fileManager.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs")
            .appendingPathComponent("TheWhisperer")
        
        try? fileManager.createDirectory(at: logsDir, withIntermediateDirectories: true)
        
        // Create log file with date
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: Date())
        
        logFileURL = logsDir.appendingPathComponent("whisperer-\(dateString).log")
        
        // Timestamp formatter
        dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    }
    
    func log(_ message: String, level: LogLevel = .info) {
        let timestamp = dateFormatter.string(from: Date())
        let logLine = "[\(timestamp)] [\(level.rawValue)] \(message)\n"
        
        // Log to system console
        switch level {
        case .debug:
            osLogger.debug("\(message)")
        case .info:
            osLogger.info("\(message)")
        case .warning:
            osLogger.warning("\(message)")
        case .error:
            osLogger.error("\(message)")
        }
        
        // Write to file
        appendToFile(logLine)
    }
    
    private func appendToFile(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        
        if fileManager.fileExists(atPath: logFileURL.path) {
            if let fileHandle = try? FileHandle(forWritingTo: logFileURL) {
                try? fileHandle.seekToEnd()
                try? fileHandle.write(contentsOf: data)
                try? fileHandle.close()
            }
        } else {
            try? data.write(to: logFileURL)
        }
    }
    
    enum LogLevel: String {
        case debug = "DEBUG"
        case info = "INFO"
        case warning = "WARN"
        case error = "ERROR"
    }
}
