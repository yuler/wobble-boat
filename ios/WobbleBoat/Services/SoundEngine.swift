import AVFoundation
import Foundation

/// Lightweight procedural audio synthesizer using AVAudioEngine (zero external audio assets).
@MainActor
final class SoundEngine {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var isStarted = false

    init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        setupAudioSession()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.65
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
            player.play()
            isStarted = true
        } catch {
            isStarted = false
        }
    }

    func playGust(intensity: Double) {
        ensureRunning()
        guard isStarted else { return }
        let clamped = max(0.3, min(1.5, intensity))
        let duration = 0.28 + clamped * 0.22
        let buffer = makeWhooshBuffer(duration: duration, gain: Float(0.22 * clamped))
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playGateGlow() {
        ensureRunning()
        guard isStarted else { return }
        let buffer = makeToneBuffer(frequencies: [523.25], duration: 0.22, gain: 0.16)
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playGatePassed() {
        ensureRunning()
        guard isStarted else { return }
        let buffer = makeArpeggioBuffer(frequencies: [523.25, 659.25, 783.99], stepDuration: 0.085, gain: 0.24)
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    func playShoreArrived(gatesPassed: Int) {
        ensureRunning()
        guard isStarted else { return }
        let notes: [Double]
        switch gatesPassed {
        case 0: notes = [392.00, 523.25]
        case 1: notes = [523.25, 659.25, 783.99]
        case 2: notes = [523.25, 659.25, 783.99, 1046.50]
        default: notes = [523.25, 659.25, 783.99, 1046.50, 1318.51]
        }
        let buffer = makeArpeggioBuffer(frequencies: notes, stepDuration: 0.11, gain: 0.24)
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    // MARK: - Procedural Buffers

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
            // Smooth swell envelope
            let env = sin(t * .pi) * (1.0 - 0.35 * t)
            seed = seed &* 1664525 &+ 1013904223
            let white = (Float(seed & 0xFFFF) / 32768.0) - 1.0
            // Sweep filter coefficient slightly for airy wind feel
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

        for i in 0..<Int(frameCount) {
            data[i] = 0
        }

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
