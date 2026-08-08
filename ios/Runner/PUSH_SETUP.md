# Push notifications on iOS

`Runner.entitlements` is present but **not wired into the Xcode project**, because
the build fails with it on the current signing team:

> Personal development teams do not support the Push Notifications capability.

The account signing these builds is a free Apple developer team. Push requires a
paid Apple Developer Program membership, which is also required to ship to the
App Store.

## What push blocks today

- **Firebase phone OTP on iOS.** Verification sends a silent push to prove the
  app is genuine. With no APNs token the SDK fails, reporting it misleadingly as
  advice about app delegate swizzling.
- **firebase_messaging.** No notifications can be delivered on iOS.

Android is unaffected: phone auth there uses Play Integrity rather than APNs.

## To enable, once on a paid team

1. Add `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;` to the Runner build
   configurations in `project.pbxproj`, or tick **Push Notifications** under
   Signing & Capabilities in Xcode, which writes the same thing.
2. Create an **APNs Authentication Key** (.p8) in the Apple Developer portal.
3. Upload it in Firebase Console under Project Settings, Cloud Messaging.

## Testing before then

Firebase test phone numbers (Authentication, Sign-in method, Phone) bypass SMS
and APNs entirely, so the OTP flow can be exercised on iOS without push.
