# android_project

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## VietQR booking demo

Use a recipient account your team is authorized to use. Replace the two
placeholders with the recipient's bank BIN or short code and account number.

```sh
flutter pub get
flutter run --dart-define=VIETQR_BANK_ID=BANK_CODE --dart-define=VIETQR_ACCOUNT_NO=ACCOUNT_NUMBER
```

In Android Studio, the same two `--dart-define` arguments can be added under
**Run → Edit Configurations → Additional run args**. Keep the recipient values
in your local run configuration.

The checkout loads the VietQR Quick Link image for the recipient, order
amount and booking reference. The QR is compatible with bank apps and can
be used to initiate a real transfer. For the demo, press **Check status**
under the QR to save the booking locally. The app does not verify payment
or mark the order as paid.

## Passport photo credits

Passport photos are bundled by place ID for offline display. See the [source, creator, and license for each photo](assets/places/ATTRIBUTION.md).
