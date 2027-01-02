import UniformTypeIdentifiers
import CryptoKit
import Security
import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private let vaultQueue = DispatchQueue(label: "ai.myovision.journal")
  private static func deviceKey() throws -> SymmetricKey {
    var query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "ai.myovision.journal",
      kSecAttrAccount as String: "v1",
      kSecReturnData as String: true
    ]
    var raw: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &raw)
    if status == errSecSuccess, let data = raw as? Data, data.count == 32 {
      return SymmetricKey(data: data)
    }
    guard status == errSecItemNotFound else { throw CocoaError(.fileReadNoPermission) }
    let key = SymmetricKey(size: .bits256)
    query.removeValue(forKey: kSecReturnData as String)
    query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    query[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
    guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else {
      throw CocoaError(.fileWriteNoPermission)
    }
    return key
  }

  private func journalChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "myovision/vault", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let queue = self?.vaultQueue,
            let args = call.arguments as? [String: Any],
            let input = args["data"] as? FlutterStandardTypedData,
            let context = args["context"] as? String,
            call.method == "seal" || call.method == "open" else {
        reply(FlutterMethodNotImplemented)
        return
      }
      queue.async {
        do {
          let key = try AppDelegate.deviceKey()
          let aad = Data(context.utf8)
          let output: Data
          if call.method == "seal" {
            guard let bytes = try AES.GCM.seal(input.data, using: key, authenticating: aad).combined else {
              throw CocoaError(.fileWriteUnknown)
            }
            output = bytes
          } else {
            let box = try AES.GCM.SealedBox(combined: input.data)
            output = try AES.GCM.open(box, using: key, authenticating: aad)
          }
          DispatchQueue.main.async { reply(FlutterStandardTypedData(bytes: output)) }
        } catch {
          DispatchQueue.main.async {
            reply(FlutterError(code: "vault", message: "Journal protection unavailable", details: nil))
          }
        }
      }
    }
  }

  private var reportResult: FlutterResult?
  private var reportFile: URL?

  private func finishExport(_ saved: Bool) {
    if let file = reportFile { try? FileManager.default.removeItem(at: file) }
    reportFile = nil
    let reply = reportResult
    reportResult = nil
    reply?(saved)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    if reportFile == nil {
      let reply = reportResult
      reportResult = nil
      reply?(nil)
    } else {
      finishExport(false)
    }
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    if reportFile != nil {
      finishExport(!urls.isEmpty)
      return
    }
    let reply = reportResult
    reportResult = nil
    guard let url = urls.first else { reply?(nil); return }
    vaultQueue.async {
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      do {
        let stream = try FileHandle(forReadingFrom: url)
        defer { try? stream.close() }
        let limit = 16 * 1024 * 1024
        var data = Data()
        while let chunk = try stream.read(upToCount: 32768), !chunk.isEmpty {
          guard data.count + chunk.count <= limit else { throw CocoaError(.fileReadTooLarge) }
          data.append(chunk)
        }
        let result = data
        DispatchQueue.main.async { reply?(FlutterStandardTypedData(bytes: result)) }
      } catch {
        DispatchQueue.main.async {
          reply?(FlutterError(code: "read", message: "Could not read backup", details: nil))
        }
      }
    }
  }

  private func saveFile(_ bytes: Data?, name: String, reply: @escaping FlutterResult) {
    guard reportResult == nil,
          let host = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController,
          host.presentedViewController == nil else {
      reply(FlutterError(code: "busy", message: "File picker unavailable", details: nil))
      return
    }
    guard let bytes = bytes else {
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: false)
      reportResult = reply
      picker.delegate = self
      picker.modalPresentationStyle = .fullScreen
      host.present(picker, animated: true)
      return
    }
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    do {
      try bytes.write(to: file, options: [.atomic, .completeFileProtection])
      let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
      reportFile = file
      reportResult = reply
      picker.delegate = self
      picker.modalPresentationStyle = .fullScreen
      host.present(picker, animated: true)
    } catch {
      reply(FlutterError(code: "write", message: "Could not prepare report", details: nil))
    }
  }

  private let speech = AVSpeechSynthesizer()
  private let voice = AVSpeechSynthesisVoice(language: "en-US")

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    journalChannel(engineBridge.applicationRegistrar.messenger())
    let deviceChannel = FlutterMethodChannel(name: "myovision/device",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    deviceChannel.setMethodCallHandler { call, reply in
      guard call.method == "sample" else { reply(FlutterMethodNotImplemented); return }
      #if targetEnvironment(simulator)
      reply(nil)
      #else
      let device = UIDevice.current
      let prior = device.isBatteryMonitoringEnabled
      device.isBatteryMonitoringEnabled = true
      defer { device.isBatteryMonitoringEnabled = prior }
      var sample: [String: Any] = [
        "os": "iOS",
        "unplugged": device.batteryState == .unplugged,
        "thermal": ProcessInfo.processInfo.thermalState.rawValue
      ]
      let level = device.batteryLevel
      if level >= 0 && level <= 1 { sample["level"] = Int((level * 100).rounded()) }
      reply(sample)
      #endif
    }
    let files = FlutterMethodChannel(name: "myovision/reports",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    files.setMethodCallHandler { [weak self] call, reply in
      guard let self = self else { reply(FlutterMethodNotImplemented); return }
      if call.method == "openVault" {
        self.saveFile(nil, name: "", reply: reply)
      } else if call.method == "saveVault", let bytes = call.arguments as? FlutterStandardTypedData {
        self.saveFile(bytes.data, name: "MYOVISION-sets.bin", reply: reply)
      } else if call.method == "saveCsv", let text = call.arguments as? String {
        self.saveFile(Data(text.utf8), name: "MYOVISION-workout.csv", reply: reply)
      } else if call.method == "savePdf", let bytes = call.arguments as? FlutterStandardTypedData {
        self.saveFile(bytes.data, name: "MYOVISION-workout.pdf", reply: reply)
      } else {
        reply(FlutterMethodNotImplemented)
      }
    }
    let channel = FlutterMethodChannel(name: "myovision/coach",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(false); return }
      switch call.method {
      case "prepare":
        result(self.voice != nil)
      case "stop":
        self.speech.stopSpeaking(at: .immediate)
        result(true)
      case "say", "sayHi", "sayMr":
        let lang = call.method == "sayHi" ? "hi" : "mr"
        let preferred = call.method == "say" ? self.voice : AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix(lang + "-") }
        guard let voice = preferred, let text = call.arguments as? String else {
          result(false)
          return
        }
        self.speech.stopSpeaking(at: .immediate)
        let cue = AVSpeechUtterance(string: text)
        cue.voice = voice
        self.speech.speak(cue)
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
