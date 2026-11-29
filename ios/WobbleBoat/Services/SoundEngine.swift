import AVFoundation
import Foundation

/// Procedural AVAudioEngine synthesizer with continuous gentle flowing river water,
/// wind whoosh, paddle tap splash, rock bump thud, gate chimes, and shore fanfare.
@MainActor
final class SoundEngine {
    private let engine = AVAudioEngine()
    private let sfxPlayer = AVAudioPlayerNode()
    private let riverPlayer = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var isStarted = false
    private(set) var isMuted = false

    init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        setupAudioSession()
        engine.attach(sfxPlayer)
        engine.attach(riverPlayer)
        engine.connect(sfxPlayer, to: engine.mainMixerNode, format: format)
        engine.connect(riverPlayer, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.7
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        engine.mainMixerNode.outputVolume = muted ? 0.0 : 0.7
    }

    func startAmbientRiverIfNeeded() {
        ensureRunning()
    }

    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func ensureRunning() {
        guard !isStarted else { return }
        do {
            try engine.start()
            sfxPlayer.play()
            let riverBuffer = makeAmbientRiverLoopBuffer(duration: 3.0, gain: 0.09)
            riverPlayer.scheduleBuffer(riverBuffer, at: nil, options: .loops, completionHandler: nil)
            riverPlayer.play()
            isStarted = true
        } catch {
            isStarted = false
        }
    }

    func playPaddleTap(chargeRatio: Double) {
        guard !isMuted else { return }
        ensureRunning()
        guard isStarted else { return }
        let freq = 240.0 + chargeRatio * 220.0
        let buffer = makeToneBuffer(frequencies: [freq], duration: 0.10, gain: 0.14)
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playGust(intensity: Double) {
        guard !isMuted else { return }
        ensureRunning()
        guard isStarted else { return }
        let clamped = max(0.3, min(1.5, intensity))
        let duration = 0.28 + clamped * 0.22
        let buffer = makeWhooshBuffer(duration: duration, gain: Float(0.24 * clamped))
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playRockHit() {
        guard !isMuted else { return }
        ensureRunning()
        guard isStarted else { return }
        let buffer = makeRockThudBuffer(duration: 0.22, gain: 0.34)
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playGateGlow() {
        guard !isMuted else { return }
        ensureRunning()
        guard isStarted else { return }
        let buffer = makeToneBuffer(frequencies: [523.25], duration: 0.22, gain: 0.16)
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playGatePassed() {
        guard !isMuted else { return }
        ensureRunning()
        guard isStarted else { return }
        let buffer = makeArpeggioBuffer(frequencies: [523.25, 659.25, 783.99], stepDuration: 0.085, gain: 0.24)
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playShoreArrived(gatesPassed: Int) {
        guard !isMuted else { return }
        ensureRunning()
        guard isStarted else { return }
        let notes: [Double] = gatesPassed >= 2
            ? [523.25, 659.25, 783.99, 1046.50, 1318.51]
            : [523.25, 659.25, 783.99, 1046.50]
        let buffer = makeArpeggioBuffer(frequencies: notes, stepDuration: 0.10, gain: 0.26)
        sfxPlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    // MARK: - Procedural Buffers

    private func makeAmbientRiverLoopBuffer(duration: Double, gain: Float) -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let data = buffer.floatChannelData![0]

        var lp1: Float = 0
        var lp2: Float = 0
        var seed: UInt32 = 0x574F_4242
        for i in 0..<Int(frameCount) {
            seed = seed &* 1664525 &+ 1013904223
            let white = (Float(seed & 0xFFFF) / 32768.0) - 1.0
            // Soft band-limited babbling brook noise
            lp1 += (white - lp1) * 0.08
            lp2 += (lp1 - lp2) * 0.03
            let band = lp1 - lp2 * 0.65
            // Gentle crossfade at loop boundaries for seamless looping
            let edge = min(Float(i), Float(Int(frameCount) - 1 - i)) / 2000.0
            let env = min(1.0, edge)
            data[i] = band * gain * env
        }
        return buffer
    }

    private func makeRockThudBuffer(duration: Double, gain: Float) -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let data = buffer.floatChannelData![0]

        var phase: Double = 0
        for i in 0..<Int(frameCount) {
            let t = Double(i) / Double(frameCount)
            let freq = 150.0 * pow(0.35, t)
            phase += 2.0 * .pi * freq / sampleRate
            let env = Float(pow(1.0 - t, 2.2))
            data[i] = Float(sin(phase)) * env * gain
        }
        return buffer
    }

    private func makeWhooshBuffer(duration: Double, gain: Float) -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let data = buffer.floatChannelData![0]

        var lowpass: Float = 0
        var seed: UInt32 = 0x1234_5678
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(frameCount)
            let env = sin(t * .pi) * (1.0 - 0.35 * t)
            seed = seed &* 1664525 &+ 1013904223
            let white = (Float(seed & 0xFFFF) / 32768.0) - 1.0
            let cutoff: Float = 0.06 + 0.12 * sin(t * .pi)
            lowpass += (white - lowpass) * cutoff
            data[i] = lowpass * env * gain
        }
        return buffer
    }

    private func makeToneBuffer(frequencies: [Double], duration: Double, gain: Float) -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let data = buffer.floatChannelData![0]

        let invCount = Float(1.0 / Double(max(1, frequencies.count)))
        for i in 0..<Int(frameCount) {
            let time = Double(i) / sampleRate
            let t = Float(i) / Float(frameCount)
            let attack = min(1.0, t * 25.0)
            let decay = pow(1.0 - t, 1.8)
            var sample: Float = 0
            for f in frequencies {
                sample += Float(sin(2.0 * .pi * f * time))
            }
            data[i] = sample * invCount * attack * decay * gain
        }
        return buffer
    }

    private func makeArpeggioBuffer(frequencies: [Double], stepDuration: Double, gain: Float) -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let totalDuration = stepDuration * Double(frequencies.count) + 0.35
        let frameCount = AVAudioFrameCount(sampleRate * totalDuration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let data = buffer.floatChannelData![0]

        for i in 0..<Int(frameCount) { data[i] = 0 }

        for (idx, freq) in frequencies.enumerated() {
            let startFrame = Int(Double(idx) * stepDuration * sampleRate)
            let noteFrames = Int(0.32 * sampleRate)
            for j in 0..<noteFrames {
                let pos = startFrame + j
                guard pos < Int(frameCount) else { break }
                let time = Double(j) / sampleRate
                let t = Float(j) / Float(noteFrames)
                let attack = min(1.0, t * 30.0)
                let decay = pow(1.0 - t, 2.0)
                let tone = Float(sin(2.0 * .pi * freq * time) + 0.25 * sin(4.0 * .pi * freq * time))
                data[pos] += tone * attack * decay * gain * 0.7
            }
        }
        return buffer
    }
}
