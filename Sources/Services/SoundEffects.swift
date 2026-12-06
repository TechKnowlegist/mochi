import AVFoundation

// Mochi "talks" entirely through short synthesized bleeps/bloops rather
// than any recorded voice or words — same reasoning as Blind Box Games'
// SoundEffects: no bundled audio assets needed, and it keeps his whole
// "vocabulary" consistent since every cue comes from the same handful of
// tone shapes.
final class SoundEffects {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate: Double = 44100
    private let format: AVAudioFormat

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? engine.start()
    }

    // MARK: - Mood vocabulary

    func playHappyBloop() {
        playTone(startFrequency: 500, endFrequency: 850, duration: 0.16, volume: 0.45)
    }

    // A rising tail at the very end reads as "a question" the same way a
    // real "bleep?" would — distinct from the flat happy bloop.
    func playHungryBleep() {
        playTone(startFrequency: 700, endFrequency: 600, duration: 0.1, volume: 0.4)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) { [weak self] in
            self?.playTone(startFrequency: 600, endFrequency: 950, duration: 0.12, volume: 0.45)
        }
    }

    func playSleepyBloop() {
        playTone(startFrequency: 420, endFrequency: 160, duration: 0.45, volume: 0.3)
    }

    func playExcitedChirp() {
        let notes: [(Double, Double)] = [(500, 700), (700, 950), (950, 1300)]
        for (i, note) in notes.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.09) { [weak self] in
                self?.playTone(startFrequency: note.0, endFrequency: note.1, duration: 0.08, volume: 0.4)
            }
        }
    }

    func playSadBloop() {
        playTone(startFrequency: 300, endFrequency: 220, duration: 0.3, volume: 0.2)
    }

    // Quiet, short, neutral — used for the little idle fidgets (bounce,
    // twitch, wiggle, etc.) so he's never completely silent between the
    // bigger mood cues, without it feeling like constant chatter.
    func playIdleBlip() {
        playTone(startFrequency: 600, endFrequency: 650, duration: 0.05, volume: 0.15)
    }

    func playDreamChime() {
        let notes: [(Double, Double)] = [(700, 900), (900, 1200), (1200, 1600)]
        for (i, note) in notes.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.14) { [weak self] in
                self?.playTone(startFrequency: note.0, endFrequency: note.1, duration: 0.18, volume: 0.35)
            }
        }
    }

    // MARK: - Low-level synthesis

    func playTone(startFrequency: Double, endFrequency: Double, duration: Double, pan: Float = 0, volume: Float = 0.4) {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }

        buffer.frameLength = frameCount
        let channel = buffer.floatChannelData![0]
        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let progress = t / duration
            let frequency = startFrequency + (endFrequency - startFrequency) * progress
            let envelope = Float(1.0 - progress)
            channel[frame] = Float(sin(2 * Double.pi * frequency * t)) * envelope * volume
        }
        schedule(buffer, pan: pan)
    }

    private func schedule(_ buffer: AVAudioPCMBuffer, pan: Float) {
        if !engine.isRunning {
            try? engine.start()
        }
        guard engine.isRunning else {
            print("Mochi — audio engine not running, skipping tone")
            return
        }
        player.pan = pan
        player.scheduleBuffer(buffer, at: nil, options: [])
        if !player.isPlaying { player.play() }
    }
}
