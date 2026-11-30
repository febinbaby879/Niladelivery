# Nila Delivery – Flutter

A single-access, local-first delivery and payment management app for Nila Homecare Plus.

## Stack
- Flutter / Dart
- GetX
- SQLite (`sqflite`)
- Geolocator
- URL Launcher

## Run
1. Install Flutter SDK and Android Studio / Xcode.
2. Extract this project.
3. Run `flutter pub get`.
4. Run `flutter run`.

## Current implementation
- Local SQLite tables for orders, items, payments and delivery history.
- Dashboard totals derived from local records.
- Orders list and delivery status updates.
- Multiple payment transactions per order with outstanding balance calculation.
- Completed delivery history.
- Nearby list sorted by GPS distance when customer coordinates exist.
- Google Maps navigation deep link.

The Dashboard includes an **Add sample order** action to test the app. Remove this test action before production release.

## Important limitations / next steps
- This build is local to one device. Two phones do not synchronize without an additional sync mechanism.
- Customer website orders are not automatically imported yet. Add a deliberate JSON import workflow or a secure sync service later.
- Customer GPS coordinates must be supplied with each order for distance sorting.
- Configure Android location permissions in `android/app/src/main/AndroidManifest.xml` and iOS location usage descriptions in `ios/Runner/Info.plist` after generating platform folders with `flutter create .`.
- Test database migrations, payment edge cases, location permissions and Android release builds on physical devices before production use.


## Location permissions

After running `flutter create .`, add these to `android/app/src/main/AndroidManifest.xml`, directly under the `<manifest>` element:

```xml
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
```

For iOS, add this to `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Nila Delivery uses your location to sort nearby customer deliveries.</string>
```

No background location permission is requested; nearby sorting uses location while the app is in use.
