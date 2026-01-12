# The-Whisperer — TODO & Execution Plan

## First Task (Do This Before Anything Else)

### ✅ Task 0: Build a rock-solid menu bar recorder that saves audio to disk

**Goal:**  
Prove that The-Whisperer can *reliably record system + mic audio* for long sessions without data loss.

**Definition of Done:**
- A menu bar app with:
  - Record / Stop button
  - Visible elapsed timer
- Audio is saved to a local file (WAV or FLAC)
- Works for:
  - 60+ minute recording
  - Screen lock / display sleep
  - App backgrounded
- File is playable in QuickTime
- No transcription yet

**Why this comes first:**  
If recording isn’t trustworthy, nothing else matters.  
Transcription, LLMs, summaries — all downstream luxuries.

---

## Phase 1 — Skeleton & Recording (Foundational)

### Menu Bar App
- [x] Create macOS menu bar app (Swift + SwiftUI)
- [x] Implement `NSStatusBar` with SwiftUI popover
- [x] Define global `AppState` (idle / recording / processing / error)
- [x] Add keyboard shortcut for Record / Stop (⌘⇧R)
- [x] Display elapsed time while recording

---

### Permissions
- [x] Request microphone permission with clear rationale
- [x] Request screen recording permission (for system audio)
- [x] Handle permission denial gracefully
- [x] Show actionable error messages (not silent failure)

---

### Audio Capture (Critical Path)
- [x] Capture microphone audio via `AVAudioEngine`
- [x] Capture system audio via `ScreenCaptureKit`
- [x] Mix mic + system audio into single stream
- [x] Write audio continuously to disk (no in-memory buffering)
- [x] Save output as WAV (16kHz mono)

---

### Resilience
- [x] Handle display sleep / wake
- [x] Handle Bluetooth mic connect/disconnect
- [x] Save partial recording if app crashes (5s flush)
- [x] Log state transitions to local log file

---

## Phase 2 — Transcription (Local Whisper)

### Whisper Integration
- [ ] Choose Whisper implementation (whisper.cpp / CoreML)
- [ ] Bundle model locally
- [ ] Create `TranscriptionService`
- [ ] Transcribe audio file offline
- [ ] Support 30–90 min recordings

---

### Chunking & Stability
- [ ] Split long audio into 5–10 min chunks
- [ ] Transcribe sequentially
- [ ] Preserve timestamps per segment
- [ ] Merge segments into full transcript
- [ ] Save raw transcript to disk

---

## Phase 3 — Structured Summaries (Local LLM)

### Data Models
- [ ] Define `TranscriptSegment`
- [ ] Define `MeetingSummary`
- [ ] Define `ActionItem` schema

---

### Summarization Pipeline
- [ ] Extract facts from transcript (non-creative)
- [ ] Generate:
  - Summary bullets
  - Action items
  - Key decisions
- [ ] Enforce deterministic formatting
- [ ] Prevent hallucinated names/dates

---

### Failure Handling
- [ ] If LLM fails, still save transcript
- [ ] If extraction is empty, explain why in output
- [ ] Never block file creation on LLM success

---

## Phase 4 — Markdown Output & Storage

### File System
- [ ] Create user-configurable output folder
- [ ] Default to `~/Documents/Meeting Minutes/`
- [ ] Atomic writes (write → rename)
- [ ] Predictable file naming:
  - `YYYY-MM-DD_HHMM.md`

---

### Markdown Formatting
- [ ] Generate clean Markdown structure
- [ ] Include metadata (date, duration)
- [ ] Keep output human-readable and editable

---

## Phase 5 — UX Trust & Polish

### Transparency
- [ ] Show “Recording”, “Processing locally…”, “Saved”
- [ ] Allow user to open output folder quickly
- [ ] Allow viewing raw transcript

---

### Performance
- [ ] Run transcription at background priority
- [ ] Avoid UI thread blocking
- [ ] Monitor CPU & thermal impact

---

## Phase 6 — Dogfooding & Hardenin
