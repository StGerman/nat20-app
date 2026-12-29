import AVFoundation

/// The phone's speaker (design §8.2, "How it plays"): a few voices into one mixer, a little louder than the files
/// are, and a limiter after it, as on the page the sounds were chosen on. The bass has a voice of its own.
/// The files are read when it is made.
@MainActor public final class Speaker {
    private struct Voice {
        let player = AVAudioPlayerNode()
        let speed = AVAudioUnitVarispeed()
        /// Its own volume: a change of it is smooth, where stopping the player clicks.
        let volume = AVAudioMixerNode()
    }

    private let engine = AVAudioEngine()
    private let mixer = AVAudioMixerNode()
    private let voices = (0..<4).map { _ in Voice() }
    /// Its own, so that a page of words never takes a voice from what happens at the table.
    private let pens = (0..<2).map { _ in Voice() }
    private var nextPen = 0
    private let bass = Voice()
    private var fading: Task<Void, Never>?
    private var next = 0
    private var files: [URL: AVAudioPCMBuffer] = [:]

    /// The volume 100 is this much over the file.
    private static let lift: Float = 6.8
    /// A take that starts in the middle comes up, and one that is cut goes down, in this many seconds.
    private static let edge = 0.004

    public init(_ shelf: SoundShelf) {
        for take in shelf.takes.values.joined() { files[take.file] = Self.read(take.file) }
        guard let format = files.values.first?.format else { return }
        #if os(iOS)
            // The silent switch silences the game, and the player's own music goes on.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        wire(format)
    }

    public func play(_ playing: Playing) {
        switch playing.part {
        case .things:
            sound(playing, with: voices[next])
            next = (next + 1) % voices.count
        case .bass:
            fading?.cancel()
            sound(playing, with: bass)
        case .pen:
            sound(playing, with: pens[nextPen])
            nextPen = (nextPen + 1) % pens.count
        }
    }

    private func sound(_ playing: Playing, with voice: Voice) {
        guard let file = files[playing.take.file], let sound = Self.cut(file, skips: playing.skips, waits: playing.waits), running else {
            return
        }
        voice.player.stop()
        voice.volume.outputVolume = Float(playing.gain)
        voice.speed.rate = Float(playing.rate)
        voice.player.scheduleBuffer(sound)
        voice.player.play()
    }

    public func hush() {
        for voice in voices { voice.volume.outputVolume = 0 }
    }

    /// A third of a second, in steps too small to hear.
    public func fade() {
        fading?.cancel()
        let from = bass.volume.outputVolume
        guard bass.player.isPlaying, from > 0 else { return }
        fading = Task { [bass] in
            for step in 1...15 {
                bass.volume.outputVolume = from * (1 - Float(step) / 15)
                try? await Task.sleep(for: .milliseconds(20))
                if Task.isCancelled { return }
            }
            bass.player.stop()
        }
    }

    public var othersPlay: Bool {
        #if os(iOS)
            AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint
        #else
            false
        #endif
    }

    /// A call, another output or the background stops the engine; the next sound starts it again.
    private var running: Bool {
        if engine.isRunning { return true }
        try? engine.start()
        return engine.isRunning
    }

    private func wire(_ format: AVAudioFormat) {
        let louder = AVAudioUnitEQ(numberOfBands: 0)
        louder.globalGain = Self.lift
        let limiter = AVAudioUnitEffect(
            audioComponentDescription: AudioComponentDescription(
                componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter,
                componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0))
        for node in [mixer, louder, limiter] { engine.attach(node) }
        for voice in voices + pens + [bass] {
            for node in [voice.player, voice.speed, voice.volume] { engine.attach(node) }
            engine.connect(voice.player, to: voice.speed, format: format)
            engine.connect(voice.speed, to: voice.volume, format: format)
            engine.connect(voice.volume, to: mixer, format: format)
        }
        engine.connect(mixer, to: louder, format: nil)
        engine.connect(louder, to: limiter, format: nil)
        engine.connect(limiter, to: engine.mainMixerNode, format: nil)
        // The hardware rests between the sounds.
        engine.isAutoShutdownEnabled = true
        engine.prepare()
    }

    private static func read(_ url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url),
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
        else { return nil }
        do { try file.read(into: buffer) } catch { return nil }
        return buffer
    }

    /// The file from `skips` seconds on, after `waits` seconds of silence.
    static func cut(_ file: AVAudioPCMBuffer, skips: Double, waits: Double) -> AVAudioPCMBuffer? {
        if skips <= 0, waits <= 0 { return file }
        let rate = file.format.sampleRate
        let (from, silence) = (Int(skips * rate), Int(waits * rate))
        let (left, ramp) = (Int(file.frameLength) - from, Int(edge * rate))
        guard left > ramp, let source = file.floatChannelData,
            let sound = AVAudioPCMBuffer(pcmFormat: file.format, frameCapacity: AVAudioFrameCount(silence + left)),
            let target = sound.floatChannelData
        else { return nil }
        sound.frameLength = AVAudioFrameCount(silence + left)
        for channel in 0..<Int(file.format.channelCount) {
            let (samples, written) = (source[channel] + from, target[channel])
            written.update(repeating: 0, count: silence)
            (written + silence).update(from: samples, count: left)
            if from > 0 { for frame in 0..<ramp { written[silence + frame] *= Float(frame) / Float(ramp) } }
        }
        return sound
    }
}
