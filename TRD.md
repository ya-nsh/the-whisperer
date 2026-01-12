# TRD — Technical Requirements Document (Swift / macOS)

This is where discipline matters.

---

## 1. Architecture Overview

**Pattern:** Modular, service-oriented
**Language:** Swift
**UI:** SwiftUI (menu bar only)
**Concurrency:** Swift Concurrency (`async/await`)
**Audio:** AVFoundation + ScreenCaptureKit
**ML:** Whisper.cpp or CoreML-ported Whisper
**LLM:** Local inference (llama.cpp / MLX)

```
MenuBarApp
 ├── RecordingService
 ├── AudioCaptureService
 ├── TranscriptionService
 ├── SummarizationService
 ├── FilePersistenceService
 └── StateController
```

---

## 2. Menu Bar App

### Responsibilities

* Display status
* Handle user input
* Never block UI thread

### Implementation

* `NSStatusBar`
* SwiftUI popover
* Observable app state

```swift
enum AppState {
    case idle
    case recording(startTime: Date)
    case processing
    case error(String)
}
```

State transitions must be explicit and logged.

---

## 3. Audio Capture

### Strategy

You **must separate concerns**:

* System audio capture
* Microphone capture
* Mixing happens *after*

#### System Audio

* Use `ScreenCaptureKit`
* Capture app/system output stream
* Requires screen recording permission

#### Microphone

* `AVAudioEngine`
* Preferred input device selection
* Handle device changes

### Output Format

* WAV or FLAC
* 16kHz mono (Whisper-optimized)
* Write continuously to disk (not memory)

This avoids catastrophic data loss.

---

## 4. RecordingService

### Responsibilities

* Start/stop recording
* Manage file lifecycle
* Handle interruptions

```swift
protocol RecordingService {
    func start() async throws
    func stop() async throws -> RecordingArtifact
}
```

`RecordingArtifact` contains:

* Audio file URL
* Duration
* Device metadata

---

## 5. TranscriptionService (Whisper)

### Model Choice

* `small` or `medium`
* Local binary invoked via Swift wrapper
* Or CoreML if performance allows

### Chunking Strategy

* Split audio into ~5–10 min segments
* Transcribe sequentially
* Merge with timestamps

```swift
struct TranscriptSegment {
    let startTime: TimeInterval
    let endTime: TimeInterval
    let text: String
}
```

Store raw transcript before any LLM touches it.

---

## 6. SummarizationService (Local LLM)

### Design Principle

**Extract → Reason → Format**

Never ask the model to “summarize freely.”

#### Step 1: Extract facts

* Decisions
* Tasks
* Dates
* Names (only if explicit)

#### Step 2: Structure

* Map extracted facts into schema

```swift
struct MeetingSummary {
    let summaryBullets: [String]
    let actionItems: [ActionItem]
    let decisions: [String]
}
```

This limits hallucinations.

---

## 7. FilePersistenceService

### Requirements

* Atomic writes
* Crash-safe
* Human-readable

### Naming Convention

```
YYYY-MM-DD_HHMM_<optional-title>.md
```

### Folder

* User-defined
* Default: `~/Documents/Meeting Minutes/`

---

## 8. Error Handling & Recovery

### Mandatory Scenarios

* Recording interrupted → save partial audio
* Transcription failure → keep audio + raw transcript
* LLM failure → still produce transcript file

Never fail silently.

---

## 9. Performance Constraints

* Recording: <5% CPU
* Transcription: background priority
* LLM inference: deferred, cancellable

Thermal throttling must not kill recording.

---

## 10. Security & Permissions

* Microphone permission
* Screen recording permission
* Clear rationale strings
* Fail gracefully if denied

---

## 11. Testing Strategy

* Unit tests for:

  * State transitions
  * File persistence
* Manual tests for:

  * Long meetings
  * Bluetooth mic switching
  * Sleep / wake cycles

Audio bugs are real-world bugs, not unit-test bugs.

---

## Strategic Reality Check

This project succeeds or fails on **boring engineering**:

* Audio reliability
* Deterministic outputs
* Trustworthiness

If you ship something that *sometimes* records, users will abandon it permanently.

The smart move:

1. Build **recording + raw transcript**
2. Dogfood for a week
3. Only then add summarization

This is how tools become indispensable instead of clever.

If you want, next we can:

* Design the **exact prompt contracts** for the LLM
* Or sketch the **Swift package layout** so this doesn’t rot as it grows
