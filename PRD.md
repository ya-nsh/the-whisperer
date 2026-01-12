Good. This is the right moment to force rigor. I’ll give you **a real PRD and a real TRD**, the kind you could hand to yourself six weeks from now and still trust. I’ll challenge assumptions where they’re fragile and keep scope tight enough to ship.

I’ll treat this as **a serious local-first macOS utility**, not a demo.

---

# PRD — Product Requirements Document

**Product name (working): The-Whisperer**
**Platform:** macOS (Apple Silicon first-class)
**Form factor:** Menu bar app
**Target user (v1):** Knowledge workers who attend 3–10 meetings/day and hate note-taking

---

## 1. Problem Statement

Meetings generate decisions and tasks, but humans are terrible at:

* Listening deeply while typing notes
* Reconstructing decisions later
* Trusting cloud-based recorders with sensitive conversations

Existing tools are either:

* Heavy, subscription-based SaaS
* Cloud-first (privacy risk)
* Over-designed with collaboration features most users don’t need

---

## 2. Product Goal

Provide a **zero-friction, local-first meeting recorder** that:

* Captures system + mic audio reliably
* Transcribes locally
* Produces *useful*, structured meeting minutes
* Saves them in a portable, human-readable format

Success is measured by:

> “I never take notes manually anymore.”

---

## 3. Non-Goals (Important)

* No real-time collaboration
* No cloud sync
* No calendar integration (v1)
* No live transcription UI
* No speaker diarization (initially)

This keeps the system robust and debuggable.

---

## 4. Core User Flow

1. User clicks menu bar icon → **Record**
2. App captures system audio + mic
3. User clicks **Stop**
4. App processes locally:

   * Transcription
   * Structuring
5. Markdown file saved automatically
6. User can open file or ignore it forever

If any step fails, user must *know* and *recover*.

---

## 5. Core Features (V1)

### 5.1 Menu Bar Control

* Idle / Recording / Processing states
* Elapsed time display
* Keyboard shortcut (configurable)

### 5.2 Audio Recording

* System audio + microphone
* Resilient to:

  * App backgrounding
  * Display sleep
  * Long sessions (2+ hours)

### 5.3 Local Transcription

* Whisper (local)
* Chunked transcription for long recordings
* Store raw + timestamped transcripts

### 5.4 Structured Output

Generate deterministic sections:

* Summary (bullets)
* Action Items (task-oriented)
* Key Decisions (facts only)

### 5.5 Storage

* Markdown files
* User-configurable folder
* Predictable naming convention

---

## 6. Privacy & Trust Guarantees

* No network calls required
* No telemetry
* No account
* All processing on-device
* Explicit permission prompts

This is a *core feature*, not marketing fluff.

---

## 7. Edge Cases to Support

* 90+ minute meetings
* Bluetooth mic switching mid-call
* User closing laptop lid
* App crash during recording
* Reboot after recording but before processing

---

## 8. Out of Scope (Future)

* Meeting search
* Cross-meeting insights
* Task export
* Calendar linking
* Team features

---

