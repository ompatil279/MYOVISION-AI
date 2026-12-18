import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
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
    finishExport(false)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    finishExport(!urls.isEmpty)
  }

  private func saveCsv(_ text: String, reply: @escaping FlutterResult) {
    guard reportResult == nil,
          let host = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController,
          host.presentedViewController == nil else {
      reply(FlutterError(code: "busy", message: "File picker unavailable", details: nil))
      return
    }
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("MYOVISION-workout.csv")
    do {
      try text.write(to: file, atomically: true, encoding: .utf8)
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
    let files = FlutterMethodChannel(name: "myovision/reports",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    files.setMethodCallHandler { [weak self] call, reply in
      guard let self = self, call.method == "saveCsv", let csv = call.arguments as? String else {
        reply(FlutterMethodNotImplemented)
        return
      }
      self.saveCsv(csv, reply: reply)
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
      case "say":
        guard let voice = self.voice, let text = call.arguments as? String else {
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
