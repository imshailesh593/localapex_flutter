import Flutter
import UIKit
import FirebaseAuth
import FirebaseMessaging

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  // Swizzling is switched off in Info.plist, so every callback Firebase would
  // normally intercept has to be handed over by hand. With it on, Messaging
  // replaced this delegate method and Auth's prober notification never reached
  // the override below, which is what kept phone sign-in failing with
  // notification-not-forwarded.

  // Hand the APNs token to Firebase Auth, which uses a silent push to verify
  // phone sign-in. Harmless when push is unavailable, since this never fires.
  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    Auth.auth().setAPNSToken(deviceToken, type: .unknown)
    Messaging.messaging().apnsToken = deviceToken
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  // Give Firebase Auth first refusal on remote notifications, so its
  // verification push is not consumed as an ordinary FCM message.
  override func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) {
    if Auth.auth().canHandleNotification(userInfo) {
      completionHandler(.noData)
      return
    }
    super.application(application, didReceiveRemoteNotification: userInfo,
                      fetchCompletionHandler: completionHandler)
  }

  // The piece that makes phone sign-in work without push.
  //
  // With no APNs token, Firebase falls back to a reCAPTCHA challenge in a web
  // view and returns through the custom URL scheme in Info.plist. Registering
  // the scheme is not enough: FlutterAppDelegate handles the callback and the
  // redirect never reaches Auth, so the challenge completes and verification
  // still fails. Offering the URL to Auth first is what closes that loop.
  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if Auth.auth().canHandle(url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }
}
