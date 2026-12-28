import AVFoundation
import EventKit
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let audioEngine = HardwareAecAudioEngine()
  private let calendarBridge = NativeCalendarHandler()
  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var calendarChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(
      name: "com.omninook/native_aec",
      binaryMessenger: messenger
    )
    methodChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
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
      case "getLastAudioError":
        result(self.audioEngine.lastAudioError)
      case "getAudioDiagnostics":
        result(self.audioEngine.diagnostics())
      case "stopCallAudio":
        self.audioEngine.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let events = FlutterEventChannel(
      name: "com.omninook/native_aec_stream",
      binaryMessenger: messenger
    )
    eventChannel = events
    events.setStreamHandler(audioEngine)

    let calChannel = FlutterMethodChannel(
      name: "com.omninook/native_calendar",
      binaryMessenger: messenger
    )
    calendarChannel = calChannel
    calChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      self.calendarBridge.handle(call: call, result: result)
    }
  }
}

/// Optional iOS EventKit bridge powering the Energy-Aware Schedule plugin (Plan S1).
final class NativeCalendarHandler {
  private let store = EKEventStore()

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "hasCalendarPermission":
      result(isAuthorized())
    case "requestCalendarPermission":
      requestAccess(result: result)
    case "fetchBusySlots":
      guard isAuthorized(),
            let args = call.arguments as? [String: Any],
            let startMs = args["startMs"] as? NSNumber,
            let endMs = args["endMs"] as? NSNumber else {
        result([])
        return
      }
      let startDate = Date(timeIntervalSince1970: startMs.doubleValue / 1000.0)
      let endDate = Date(timeIntervalSince1970: endMs.doubleValue / 1000.0)
      let predicate = store.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
      let events = store.events(matching: predicate)
      let mapped: [[String: Any]] = events.map { ev in
        [
          "id": ev.eventIdentifier ?? "",
          "title": ev.title ?? "日程",
          "startMs": Int64(ev.startDate.timeIntervalSince1970 * 1000.0),
          "endMs": Int64(ev.endDate.timeIntervalSince1970 * 1000.0),
        ]
      }
      result(mapped)
    case "upsertCalendarEvent":
      guard isAuthorized(),
            let args = call.arguments as? [String: Any],
            let title = args["title"] as? String,
            let startMs = args["startMs"] as? NSNumber,
            let endMs = args["endMs"] as? NSNumber else {
        result(nil)
        return
      }
      let existingId = args["eventId"] as? String
      let event: EKEvent =
        (existingId != nil ? store.event(withIdentifier: existingId!) : nil) ?? EKEvent(eventStore: store)
      event.title = title
      event.notes = args["notes"] as? String
      event.startDate = Date(timeIntervalSince1970: startMs.doubleValue / 1000.0)
      event.endDate = Date(timeIntervalSince1970: endMs.doubleValue / 1000.0)
      if event.calendar == nil {
        event.calendar = store.defaultCalendarForNewEvents
      }
      do {
        try store.save(event, span: .thisEvent)
        result(event.eventIdentifier)
      } catch {
        result(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func isAuthorized() -> Bool {
    let status = EKEventStore.authorizationStatus(for: .event)
    if #available(iOS 17.0, *) {
      return status == .fullAccess || status == .authorized
    }
    return status == .authorized
  }

  private func requestAccess(result: @escaping FlutterResult) {
    if isAuthorized() {
      result(true)
      return
    }
    if #available(iOS 17.0, *) {
      store.requestFullAccessToEvents { granted, _ in
        DispatchQueue.main.async {
          result(granted)
        }
      }
    } else {
      store.requestAccess(to: .event) { granted, _ in
        DispatchQueue.main.async {
          result(granted)
        }
      }
    }
  }
}

/// Full-duplex iOS hardware AEC engine backed by AVAudioSession(.voiceChat) and
/// AVAudioEngine inputNode.setVoiceProcessingEnabled(true) (VoiceProcessingIO AudioUnit).
final class HardwareAecAudioEngine: NSObject, FlutterStreamHandler {
  private var engine: AVAudioEngine?
  private var playerNode: AVAudioPlayerNode?

  private var eventSink: FlutterEventSink?
  private var isRunning = false
  private var isMuted = false
  private var latestAiRms: Double = 0.0
  private var playbackFormat: AVAudioFormat?
  private var aecActive = false
  private(set) var lastAudioError: String?

  private var tapCount = 0
  private var onListenCount = 0
  private var onCancelCount = 0
  private var sinkNilCount = 0
  private var emitCount = 0
  private var lastInputRate: Double = 0.0
  private var lastInputCh: Int = 0

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    self.onListenCount += 1
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    self.onCancelCount += 1
    return nil
  }

  func diagnostics() -> [String: Any] {
    let session = AVAudioSession.sharedInstance()
    return [
      "engineRunning": engine?.isRunning ?? false,
      "tapCount": tapCount,
      "onListenCount": onListenCount,
      "onCancelCount": onCancelCount,
      "sinkNilCount": sinkNilCount,
      "emitCount": emitCount,
      "aecActive": aecActive,
      "inputRate": lastInputRate,
      "inputCh": lastInputCh,
      "sessionRate": session.sampleRate,
      "lastError": lastAudioError ?? "",
    ]
  }

  func start(
    inputSampleRate: Double = 16000.0,
    playbackSampleRate: Double = 24000.0,
    speakerphone: Bool = true
  ) -> Bool {
    if isRunning {
      return true
    }
    lastAudioError = nil
    tapCount = 0
    sinkNilCount = 0
    emitCount = 0
    lastInputRate = 0.0
    lastInputCh = 0

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playAndRecord,
        mode: .voiceChat,
        options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
      )
      try session.setPreferredIOBufferDuration(0.02)
      try session.setActive(true)
      if speakerphone {
        try? session.overrideOutputAudioPort(.speaker)
      } else {
        try? session.overrideOutputAudioPort(.none)
      }

      // Standard non-interleaved Float32 format required by AVAudioMixerNode on iOS.
      guard let downlinkFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: playbackSampleRate,
        channels: 1,
        interleaved: false
      ) else {
        lastAudioError = "无法创建下行音频格式（downlink=\(playbackSampleRate)Hz）"
        return false
      }
      playbackFormat = downlinkFormat

      // Create fresh engine & player after AVAudioSession is active.
      let eng = AVAudioEngine()
      let player = AVAudioPlayerNode()
      let inputNode = eng.inputNode
      let outputNode = eng.outputNode
      let mainMixer = eng.mainMixerNode

      eng.attach(player)
      eng.connect(player, to: mainMixer, format: downlinkFormat)

      // Enable VoiceProcessingIO on BOTH input and output nodes while stopped.
      do {
        try inputNode.setVoiceProcessingEnabled(true)
        try outputNode.setVoiceProcessingEnabled(true)
        aecActive = true
      } catch {
        aecActive = false
        try? inputNode.setVoiceProcessingEnabled(false)
        try? outputNode.setVoiceProcessingEnabled(false)
        lastAudioError = "硬件回声消除未启用（已降级）：\(error.localizedDescription)"
      }

      let busFormat = inputNode.outputFormat(forBus: 0)
      lastInputRate = busFormat.sampleRate
      lastInputCh = Int(busFormat.channelCount)
      let tapFormat: AVAudioFormat? =
        (busFormat.sampleRate > 0 && busFormat.channelCount > 0) ? busFormat : nil

      inputNode.removeTap(onBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: tapFormat) { [weak self] buffer, _ in
        guard let self = self, self.isRunning else { return }
        self.handleCapturedBuffer(buffer, targetSampleRate: inputSampleRate, aecActive: self.aecActive)
      }

      self.engine = eng
      self.playerNode = player
      self.isRunning = true

      eng.prepare()
      try eng.start()
      player.play()
      return true
    } catch {
      lastAudioError = "AVAudioEngine 启动失败：\(error.localizedDescription)"
      stop()
      return false
    }
  }

  private func handleCapturedBuffer(
    _ buffer: AVAudioPCMBuffer,
    targetSampleRate: Double,
    aecActive: Bool
  ) {
    tapCount += 1
    let srcFrameCount = Int(buffer.frameLength)
    guard srcFrameCount > 0 else { return }
    let srcSampleRate = max(1.0, buffer.format.sampleRate)
    lastInputRate = srcSampleRate
    lastInputCh = Int(buffer.format.channelCount)
    let outSampleRate = max(1.0, targetSampleRate)
    let outFrameCount = max(1, Int((Double(srcFrameCount) * outSampleRate / srcSampleRate).rounded()))
    let byteCount = outFrameCount * MemoryLayout<Int16>.size

    let payload: Data
    let userRms: Double
    if isMuted {
      payload = Data(count: byteCount)
      userRms = 0.0
    } else if let floatPtr = buffer.floatChannelData?[0] {
      var outData = Data(count: byteCount)
      var sumSq = 0.0
      let step = srcSampleRate / outSampleRate
      outData.withUnsafeMutableBytes { rawOut in
        guard let dst = rawOut.bindMemory(to: Int16.self).baseAddress else { return }
        for i in 0..<outFrameCount {
          let srcPos = Double(i) * step
          let idx0 = min(srcFrameCount - 1, max(0, Int(srcPos)))
          let idx1 = min(srcFrameCount - 1, idx0 + 1)
          let frac = Float(srcPos - Double(idx0))
          var sample = floatPtr[idx0] * (1.0 - frac) + floatPtr[idx1] * frac
          if sample.isNaN || !sample.isFinite {
            sample = 0.0
          }
          sample = min(1.0, max(-1.0, sample))
          dst[i] = Int16((sample * 32767.0).rounded())
          sumSq += Double(sample * sample)
        }
      }
      payload = outData
      userRms = min(1.0, max(0.0, sqrt(sumSq / Double(outFrameCount)) * 3.2))
    } else if let int16Ptr = buffer.int16ChannelData?[0] {
      var outData = Data(count: byteCount)
      var sumSq = 0.0
      let step = srcSampleRate / outSampleRate
      outData.withUnsafeMutableBytes { rawOut in
        guard let dst = rawOut.bindMemory(to: Int16.self).baseAddress else { return }
        for i in 0..<outFrameCount {
          let srcPos = Double(i) * step
          let idx0 = min(srcFrameCount - 1, max(0, Int(srcPos)))
          let idx1 = min(srcFrameCount - 1, idx0 + 1)
          let frac = Float(srcPos - Double(idx0))
          let s0 = Float(int16Ptr[idx0]) / 32768.0
          let s1 = Float(int16Ptr[idx1]) / 32768.0
          let sample = min(1.0, max(-1.0, s0 * (1.0 - frac) + s1 * frac))
          dst[i] = Int16((sample * 32767.0).rounded())
          sumSq += Double(sample * sample)
        }
      }
      payload = outData
      userRms = min(1.0, max(0.0, sqrt(sumSq / Double(outFrameCount)) * 3.2))
    } else {
      lastAudioError = "不支持的麦克风缓冲区格式（fmt=\(buffer.format.commonFormat.rawValue), sr=\(srcSampleRate), ch=\(buffer.format.channelCount)）"
      return
    }

    let route = detectCurrentRoute()
    let aiRmsSnapshot = latestAiRms
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      guard let sink = self.eventSink else {
        self.sinkNilCount += 1
        return
      }
      self.emitCount += 1
      sink([
        "pcm": FlutterStandardTypedData(bytes: payload),
        "userRms": userRms,
        "aiRms": aiRmsSnapshot,
        "route": route,
        "aecEnabled": aecActive,
      ])
    }
  }

  func enqueuePlaybackPcm(_ data: Data) {
    guard isRunning, let player = playerNode, !data.isEmpty, let format = playbackFormat else { return }
    let sampleCount = data.count / MemoryLayout<Int16>.size
    guard sampleCount > 0,
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(sampleCount)),
          let dst = buffer.floatChannelData?[0] else {
      return
    }
    buffer.frameLength = AVAudioFrameCount(sampleCount)

    var sumSq = 0.0
    data.withUnsafeBytes { rawBuffer in
      for i in 0..<sampleCount {
        let offset = i * MemoryLayout<Int16>.size
        let lo = UInt16(rawBuffer[offset])
        let hi = UInt16(rawBuffer[offset + 1]) << 8
        let sample = Int16(bitPattern: lo | hi)
        let normalized = Float(sample) / 32768.0
        dst[i] = normalized
        sumSq += Double(normalized * normalized)
      }
    }
    latestAiRms = min(1.0, max(0.0, sqrt(sumSq / Double(sampleCount)) * 3.2))
    if !player.isPlaying {
      player.play()
    }
    player.scheduleBuffer(buffer) { [weak self] in
      self?.latestAiRms = 0.0
    }
  }

  func flushPlaybackBuffer() {
    latestAiRms = 0.0
    guard let player = playerNode else { return }
    player.stop()
    if isRunning {
      player.play()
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
    if let eng = engine {
      eng.inputNode.removeTap(onBus: 0)
    }
    playerNode?.stop()
    engine?.stop()
    playerNode = nil
    engine = nil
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
}
