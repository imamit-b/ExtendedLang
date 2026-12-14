import AVFoundation
import ScreenCaptureKit

/// Captures all system audio (every app) with ScreenCaptureKit and emits
/// 16 kHz mono Int16 PCM chunks.
final class AudioCapture: NSObject, SCStreamOutput, SCStreamDelegate {
    var onPCM: ((Data) -> Void)?
    var onStopped: ((String) -> Void)?

    private var stream: SCStream?
    private let queue = DispatchQueue(label: "extendedlang.audio")
    private let outFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000,
                                          channels: 1, interleaved: true)!
    private var converter: AVAudioConverter?
    private var converterInput: AVAudioFormat?

    func start() async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first else {
            throw NSError(domain: "ExtendedLang", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "No display found"])
        }
        // Audio capture is system-wide; the display filter is only required by the API.
        let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])
        let cfg = SCStreamConfiguration()
        cfg.capturesAudio = true
        cfg.excludesCurrentProcessAudio = true
        cfg.sampleRate = 16000
        cfg.channelCount = 1
        cfg.width = 2
        cfg.height = 2
        cfg.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        cfg.showsCursor = false

        let s = SCStream(filter: filter, configuration: cfg, delegate: self)
        try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        try await s.startCapture()
        stream = s
    }

    func stop() {
        let s = stream
        stream = nil
        Task { try? await s?.stopCapture() }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        self.stream = nil
        onStopped?(error.localizedDescription)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sb: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sb.isValid, let data = convert(sb) else { return }
        onPCM?(data)
    }

    private func convert(_ sb: CMSampleBuffer) -> Data? {
        guard let desc = sb.formatDescription,
              var asbd = desc.audioStreamBasicDescription,
              let inFormat = AVAudioFormat(streamDescription: &asbd) else { return nil }
        let frames = AVAudioFrameCount(sb.numSamples)
        guard frames > 0,
              let inBuf = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: frames) else { return nil }
        inBuf.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(
            sb, at: 0, frameCount: Int32(frames), into: inBuf.mutableAudioBufferList) == noErr else { return nil }

        if converter == nil || converterInput != inFormat {
            converter = AVAudioConverter(from: inFormat, to: outFormat)
            converterInput = inFormat
        }
        guard let converter else { return nil }
        let capacity = AVAudioFrameCount(Double(frames) * 16000 / inFormat.sampleRate) + 64
        guard let outBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { return nil }

        var fed = false
        var error: NSError?
        converter.convert(to: outBuf, error: &error) { _, status in
            if fed { status.pointee = .noDataNow; return nil }
            fed = true
            status.pointee = .haveData
            return inBuf
        }
        guard error == nil, outBuf.frameLength > 0, let ch = outBuf.int16ChannelData else { return nil }
        return Data(bytes: ch[0], count: Int(outBuf.frameLength) * 2)
    }
}
