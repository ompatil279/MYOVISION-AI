import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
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
