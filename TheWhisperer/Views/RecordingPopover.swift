import SwiftUI

struct RecordingPopover: View {
    @Environment(AppStateController.self) private var appStateController
    @State private var recordingService: RecordingService?
    @State private var elapsedTime: TimeInterval = 0
    @State private var timer: Timer?
    
    var body: some View {
        VStack(spacing: 16) {
            // Header
            Text("The Whisperer")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            Divider()
            
            // Status display
            statusView
            
            // Main action button
            actionButton
            
            Divider()
            
            // Footer actions
            HStack {
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                
                Spacer()
                
                if case .error(let message) = appStateController.state {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }
        }
        .padding()
        .frame(width: 280)
        .onAppear {
            recordingService = RecordingService()
        }
    }
    
    @ViewBuilder
    private var statusView: some View {
        switch appStateController.state {
        case .idle:
            VStack(spacing: 8) {
                Image(systemName: "waveform.circle")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                Text("Ready to record")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
        case .recording:
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(.red)
                        .frame(width: 12, height: 12)
                        .opacity(pulsingOpacity)
                    Text("Recording")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                }
                
                Text(formatTime(elapsedTime))
                    .font(.system(size: 48, weight: .light, design: .monospaced))
                    .foregroundStyle(.primary)
            }
            
        case .processing:
            VStack(spacing: 8) {
                ProgressView()
                    .scaleEffect(1.5)
                Text("Processing...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
        case .error:
            VStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.orange)
                Text("An error occurred")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    @ViewBuilder
    private var actionButton: some View {
        switch appStateController.state {
        case .idle:
            Button(action: startRecording) {
                HStack {
                    Image(systemName: "record.circle")
                    Text("Start Recording")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .keyboardShortcut("r", modifiers: [.command, .shift])
            
        case .recording:
            Button(action: stopRecording) {
                HStack {
                    Image(systemName: "stop.circle")
                    Text("Stop Recording")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(.gray)
            .keyboardShortcut("r", modifiers: [.command, .shift])
            
        case .processing:
            Button(action: {}) {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Processing...")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            .disabled(true)
            
        case .error:
            Button(action: { appStateController.clearError() }) {
                HStack {
                    Image(systemName: "arrow.clockwise")
                    Text("Try Again")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
        }
    }
    
    // MARK: - Actions
    
    private func startRecording() {
        Task {
            do {
                try await recordingService?.start()
                appStateController.startRecording()
                startTimer()
            } catch {
                appStateController.setError(error.localizedDescription)
            }
        }
    }
    
    private func stopRecording() {
        Task {
            do {
                stopTimer()
                let artifact = try await recordingService?.stop()
                appStateController.stopRecording()
                
                // For Phase 1, we just finish immediately after saving
                // Phase 2 will add transcription here
                appStateController.finishProcessing()
                
                if let artifact = artifact {
                    Logger.shared.log("Recording saved: \(artifact.fileURL.path)")
                }
            } catch {
                appStateController.setError(error.localizedDescription)
            }
        }
    }
    
    // MARK: - Timer
    
    private func startTimer() {
        elapsedTime = 0
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if let elapsed = appStateController.elapsedTime {
                elapsedTime = elapsed
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    // MARK: - Helpers
    
    private func formatTime(_ interval: TimeInterval) -> String {
        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60
        let seconds = Int(interval) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private var pulsingOpacity: Double {
        // Simple pulsing effect
        let time = Date().timeIntervalSinceReferenceDate
        return 0.5 + 0.5 * sin(time * 2)
    }
}

#Preview {
    RecordingPopover()
        .environment(AppStateController())
}
