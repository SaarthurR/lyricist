// Ported from AppleIntelligenceGlowEffect's MusicGlow (github.com/jacobamobin/AppleIntelligenceGlowEffect, MIT, Jacob Mobin).
// License: licenses/AppleIntelligenceGlowEffect.txt. Changed: taps every audio process of the given bundle ID
// (Spotify plays through helpers) instead of one PID; main-actor wrapper simplified.
import AppKit
import CoreAudio

/// IO callback only copies Float32 samples into preallocated storage. It never waits for the FFT.
private final class AudioRing {
    let lock = NSLock()
    let capacity = 8192
    let storage = UnsafeMutablePointer<Float>.allocate(capacity: 8192)
    let rightStorage = UnsafeMutablePointer<Float>.allocate(capacity: 8192)
    var cursor = 0
    var total = 0
    var lastRead = 0
    var volume: Float = 1
    init() { storage.initialize(repeating: 0, count: 8192); rightStorage.initialize(repeating: 0, count: 8192) }
    deinit {
        storage.deinitialize(count: 8192); storage.deallocate()
        rightStorage.deinitialize(count: 8192); rightStorage.deallocate()
    }
    func push(_ list: UnsafePointer<AudioBufferList>) {
        guard lock.try() else { return }
        defer { lock.unlock() }
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
        guard let first = buffers.first, let data = first.mData else { return }
        let channels = max(1, Int(first.mNumberChannels))
        let frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size / channels
        let values = data.assumingMemoryBound(to: Float.self)
        let separateRight = buffers.count > 1 ? buffers[1] : first
        let rightValues = separateRight.mData?.assumingMemoryBound(to: Float.self)
        let rightChannels = max(1, Int(separateRight.mNumberChannels))
        let rightFrames = Int(separateRight.mDataByteSize) / MemoryLayout<Float>.size / rightChannels
        for frame in 0..<frames {
            let sample = values[frame * channels]
            let right: Float
            if channels > 1 { right = values[frame * channels + 1] }
            else if let rightValues, frame < rightFrames { right = rightValues[frame * rightChannels] }
            else { right = sample }
            storage[cursor] = sample.isFinite ? sample : 0
            rightStorage[cursor] = right.isFinite ? right : 0
            cursor = (cursor + 1) % capacity
        }
        total &+= frames
    }
    func latest() -> (left: [Float], right: [Float], volume: Float)? {
        lock.lock(); defer { lock.unlock() }
        guard total >= 2048, total != lastRead else { return nil }
        lastRead = total
        let start = (cursor - 2048 + capacity) % capacity
        return ((0..<2048).map { storage[(start + $0) % capacity] },
                (0..<2048).map { rightStorage[(start + $0) % capacity] }, volume)
    }
}

/// Owns one tap session at a time. Call from the main thread.
final class AudioCapture {
    var onFeatures: ((AudioFeatures) -> Void)?
    private let captureQueue = DispatchQueue(label: "Lyricist.glow.capture", qos: .userInitiated)
    private let listening = DispatchQueue(label: "Lyricist.glow.fft", qos: .userInitiated)
    private let hearing = SteadyHearing()  // keeps what it knows of the song over a pause; only used on `listening`
    private var session: AudioTapSession?
    private var bundleID: String?
    private var generation = 0
    var volume = 1.0 {
        didSet { if volume != oldValue { captureQueue.async { [self, volume] in session?.setVolume(volume) } } }
    }

    /// Brings up macOS's question about the sound now. With nothing playing it would only come with the first song.
    /// Listens to any app (every name starts with ""), because a quiet Spotify has nothing to listen to, and stops at once.
    static func askPermission() {
        DispatchQueue.global(qos: .userInitiated).async {
            let session = AudioTapSession()
            do { try session.start(bundlePrefix: "", volume: 1, hearing: SteadyHearing(), on: .global()) { _ in } } catch { NSLog("Lyricist glow: \(error.localizedDescription)") }
            session.stop()
        }
    }

    /// Start tapping `bundleID` (nil stops). No-op if already tapping it. True when it starts: features come once there is sound.
    @discardableResult func reconcile(bundleID newID: String?) -> Bool {
        guard newID != bundleID else { return false }
        stop()
        guard let newID else { return false }
        bundleID = newID
        let token = generation
        captureQueue.async { [self, volume] in
            let next = AudioTapSession()
            do {
                try next.start(bundlePrefix: newID, volume: volume, hearing: hearing, on: listening) { [weak self] features in
                    DispatchQueue.main.async {
                        guard let self, token == self.generation else { return }
                        self.onFeatures?(features)
                    }
                }
                session = next
            } catch {
                next.stop()
                NSLog("Lyricist glow: \(error.localizedDescription)")
                // Let the next reconcile retry (e.g. the player had no audio process yet).
                DispatchQueue.main.async { [weak self] in
                    guard let self, generation == token else { return }
                    self.bundleID = nil
                    onFeatures?(.silence)
                }
            }
        }
        return true
    }

    func stop() {
        generation += 1; bundleID = nil
        captureQueue.async { [self] in session?.stop(); session = nil }
    }
}

/// Native resource lifetime is serialized off the UI thread, including permission/start waits.
private final class AudioTapSession {
    private var tap: AudioObjectID = 0
    private var device: AudioObjectID = 0
    private var ioProc: AudioDeviceIOProcID?
    private var ring: AudioRing?
    private var timer: DispatchSourceTimer?

    private static func processObjects(bundlePrefix: String) -> [AudioObjectID] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.filter { id in
            var bundleAddress = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyBundleID, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            var value: Unmanaged<CFString>?
            var valueSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            guard AudioObjectGetPropertyData(id, &bundleAddress, 0, nil, &valueSize, &value) == noErr,
                  let bundle = value?.takeRetainedValue() as String? else { return false }
            return bundle.hasPrefix(bundlePrefix)
        }
    }

    func start(bundlePrefix: String, volume: Double, hearing: SteadyHearing, on queue: DispatchQueue, deliver: @escaping (AudioFeatures) -> Void) throws {
        let processes = Self.processObjects(bundlePrefix: bundlePrefix)
        guard !processes.isEmpty else { throw CaptureError.message("\(bundlePrefix) has no audio process yet") }
        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.name = "Lyricist glow"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try check(AudioHardwareCreateProcessTap(description, &tap))
        var format = AudioStreamBasicDescription()
        var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &format))
        guard format.mFormatID == kAudioFormatLinearPCM, format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32, format.mSampleRate > 0 else {
            throw CaptureError.message("Unsupported tap format")
        }
        let config: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Lyricist glow analysis",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            // Do not wait for the source's first audio: buffering/silence must stay nonblocking.
            kAudioAggregateDeviceTapAutoStartKey: false,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]
        ]
        try check(AudioHardwareCreateAggregateDevice(config as CFDictionary, &device))
        let buffer = AudioRing(); ring = buffer
        buffer.volume = Float(volume)
        try check(AudioDeviceCreateIOProcIDWithBlock(&ioProc, device, nil) { _, input, _, _, _ in buffer.push(input) })
        try check(AudioDeviceStart(device, ioProc))
        let sampleRate = format.mSampleRate
        var wait = SoundWait()
        let clock = DispatchSource.makeTimerSource(queue: queue)
        clock.schedule(deadline: .now(), repeating: 1.0 / 60, leeway: .milliseconds(1))
        var lastFrame = AudioFeatures.silence
        var lastSampleTime = ProcessInfo.processInfo.systemUptime
        clock.setEventHandler {
            let now = ProcessInfo.processInfo.systemUptime
            let samples = buffer.latest()
            if !wait.isOver, !wait.hear(samples.map { $0.left + $0.right } ?? [], elapsed: 1 / 60) { lastSampleTime = now; return }
            if let samples {
                lastFrame = hearing.hear(left: samples.left, right: samples.right, volume: samples.volume, sampleRate: sampleRate, elapsed: Float(now - lastSampleTime))
                lastSampleTime = now
            } else if now - lastSampleTime > 0.10 { lastFrame = .silence }
            deliver(lastFrame)
        }
        timer = clock; clock.resume()
    }

    func setVolume(_ volume: Double) { ring?.lock.withLock { ring?.volume = Float(volume) } }

    func stop() {
        timer?.cancel(); timer = nil
        if device != 0 {
            if let ioProc { AudioDeviceStop(device, ioProc); AudioDeviceDestroyIOProcID(device, ioProc) }
            AudioHardwareDestroyAggregateDevice(device)
        }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }
        ioProc = nil; device = 0; tap = 0; ring = nil
    }

    private func check(_ code: OSStatus) throws {
        if code != noErr { throw CaptureError.message("Core Audio \(code); check System Audio Recording permission") }
    }
    deinit { stop() }
}

private enum CaptureError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let value) = self { return value }; return nil }
}
