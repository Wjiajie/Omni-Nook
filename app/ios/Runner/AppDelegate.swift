import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let audioEngine = HardwareAecAudioEngine()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let methodChannel = FlutterMethodChannel(
      name: "com.omninook/native_aec",
      binaryMessenger: messenger
    )
    methodChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "startCallAudio":
        let args = call.arguments as? [String: Any]
        let inputSampleRate = args?["inputSampleRate"] as? Double
          ?? args?["sampleRate"] as? Double
          ?? 16000.0
        let playbackSampleRate = args?["playbackSampleRate"] as? Double ?? 24000.0
        let speakerphone = args?["speakerphone"] as? Bool ?? true
        result(
          self.audioEngine.start(
            inputSampleRate: inputSampleRate,
            playbackSampleRate: playbackSampleRate,
            speakerphone: speakerphone
          )
        )
      case "enqueuePlaybackPcm":
        if let args = call.arguments as? [String: Any],
           let typed = args["pcm"] as? FlutterStandardTypedData {
          self.audioEngine.enqueuePlaybackPcm(typed.data)
        }
        result(nil)
      case "flushPlaybackBuffer":
        self.audioEngine.flushPlaybackBuffer()
        result(nil)
      case "setMuted":
        let args = call.arguments as? [String: Any]
        self.audioEngine.setMuted(args?["muted"] as? Bool ?? false)
        result(nil)
      case "setSpeakerphone":
        let args = call.arguments as? [String: Any]
        self.audioEngine.setSpeakerphone(args?["enabled"] as? Bool ?? true)
        result(nil)
      case "stopCallAudio":
        self.audioEngine.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let eventChannel = FlutterEventChannel(
      name: "com.omninook/native_aec_stream",
      binaryMessenger: messenger
    )
    eventChannel.setStreamHandler(audioEngine)
  }
}

/// Full-duplex iOS hardware AEC engine backed by AVAudioSession(.voiceChat) and
/// AVAudioEngine inputNode.setVoiceProcessingEnabled(true) (VoiceProcessingIO AudioUnit).
final class HardwareAecAudioEngine: NSObject, FlutterStreamHandler {
  private let engine = AVAudioEngine()
  private let playerNode = AVAudioPlayerNode()
  private let stateQueue = DispatchQueue(label: "com.omninook.aec.state")

  private var eventSink: FlutterEventSink?
  private var isRunning = false
  private var isMuted = false
  private var latestAiRms: Double = 0.0
  private var playbackFormat: AVAudioFormat?
  private var converter: AVAudioConverter?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stateQueue.async {
      self.eventSink = events
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stateQueue.async {
      self.eventSink = nil
    }
    return nil
  }

  func start(
    inputSampleRate: Double = 16000.0,
    playbackSampleRate: Double = 24000.0,
    speakerphone: Bool = true
  ) -> Bool {
    if isRunning {
      return true
    }
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playAndRecord,
        mode: .voiceChat,
        options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
      )
      try session.setPreferredSampleRate(playbackSampleRate)
      try session.setPreferredIOBufferDuration(0.02)
      try session.setActive(true)
      if speakerphone {
        try? session.overrideOutputAudioPort(.speaker)
      } else {
        try? session.overrideOutputAudioPort(.none)
      }

      let inputNode = engine.inputNode
      var aecActive = false
      do {
        try inputNode.setVoiceProcessingEnabled(true)
        aecActive = true
      } catch {
        aecActive = false
      }

      guard let uplinkFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: inputSampleRate,
        channels: 1,
        interleaved: true
      ), let downlinkFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: playbackSampleRate,
        channels: 1,
        interleaved: true
      ) else {
        return false
      }
      playbackFormat = downlinkFormat

      if !engine.attachedNodes.contains(playerNode) {
        engine.attach(playerNode)
      }
      engine.disconnectNodeOutput(playerNode)
      engine.connect(playerNode, to: engine.mainMixerNode, format: downlinkFormat)

      let inputFormat = inputNode.outputFormat(forBus: 0)
      converter = AVAudioConverter(from: inputFormat, to: uplinkFormat)

      inputNode.removeTap(onBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
        guard let self = self, self.isRunning else { return }
        self.handleCapturedBuffer(buffer, targetFormat: uplinkFormat, aecActive: aecActive)
      }

      engine.prepare()
      try engine.start()
      playerNode.play()
      isRunning = true
      return true
    } catch {
      stop()
      return false
    }
  }

  private func handleCapturedBuffer(
    _ buffer: AVAudioPCMBuffer,
    targetFormat: AVAudioFormat,
    aecActive: Bool
  ) {
    guard let converter = converter else { return }
    let ratio = targetFormat.sampleRate / buffer.format.sampleRate
    let outCapacity = AVAudioFrameCount(max(1.0, Double(buffer.frameLength) * ratio + 32.0))
    guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outCapacity) else {
      return
    }

    var consumed = false
    var convertError: NSError?
    let inputBlock: AVAudioConverterInputBlock = { _, outStatus in
      if consumed {
        outStatus.pointee = .noDataNow
        return nil
      }
      consumed = true
      outStatus.pointee = .haveData
      return buffer
    }

    converter.convert(to: outBuffer, error: &convertError, withInputFrom: inputBlock)
    guard convertError == nil,
          outBuffer.frameLength > 0,
          let int16Ptr = outBuffer.int16ChannelData else {
      return
    }

    let byteCount = Int(outBuffer.frameLength) * MemoryLayout<Int16>.size
    let payload: Data
    let userRms: Double
    if isMuted {
      payload = Data(count: byteCount)
      userRms = 0.0
    } else {
      payload = Data(bytes: int16Ptr[0], count: byteCount)
      userRms = computeInt16Rms(int16Ptr[0], count: Int(outBuffer.frameLength))
    }

    let route = detectCurrentRoute()
    let aiRmsSnapshot = latestAiRms
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?([
        "pcm": FlutterStandardTypedData(bytes: payload),
        "userRms": userRms,
        "aiRms": aiRmsSnapshot,
        "route": route,
        "aecEnabled": aecActive,
      ])
    }
  }

  func enqueuePlaybackPcm(_ data: Data) {
    guard isRunning, !data.isEmpty, let format = playbackFormat else { return }
    let frameCount = UInt32(data.count / MemoryLayout<Int16>.size)
    guard frameCount > 0,
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
          let dst = buffer.int16ChannelData else {
      return
    }
    buffer.frameLength = frameCount
    data.withUnsafeBytes { rawBuffer in
      if let src = rawBuffer.baseAddress {
        memcpy(dst[0], src, Int(frameCount) * MemoryLayout<Int16>.size)
      }
    }
    latestAiRms = computeInt16Rms(dst[0], count: Int(frameCount))
    if !playerNode.isPlaying {
      playerNode.play()
    }
    playerNode.scheduleBuffer(buffer) { [weak self] in
      self?.latestAiRms = 0.0
    }
  }

  func flushPlaybackBuffer() {
    latestAiRms = 0.0
    playerNode.stop()
    if isRunning {
      playerNode.play()
    }
  }

  func setMuted(_ muted: Bool) {
    isMuted = muted
  }

  func setSpeakerphone(_ enabled: Bool) {
    let session = AVAudioSession.sharedInstance()
    try? session.overrideOutputAudioPort(enabled ? .speaker : .none)
  }

  func stop() {
    isRunning = false
    latestAiRms = 0.0
    engine.inputNode.removeTap(onBus: 0)
    playerNode.stop()
    engine.stop()
    converter = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func detectCurrentRoute() -> String {
    let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
    for port in outputs {
      switch port.portType {
      case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE:
        return "bluetooth"
      case .headphones, .headsetMic:
        return "wired"
      case .builtInSpeaker:
        return "speaker"
      case .builtInReceiver:
        return "earpiece"
      default:
        continue
      }
    }
    return "speaker"
  }

  private func computeInt16Rms(_ samples: UnsafePointer<Int16>, count: Int) -> Double {
    guard count > 0 else { return 0.0 }
    var sumSq = 0.0
    for i in 0..<count {
      let normalized = Double(samples[i]) / 32768.0
      sumSq += normalized * normalized
    }
    return min(1.0, max(0.0, sqrt(sumSq / Double(count)) * 3.2))
  }
}
