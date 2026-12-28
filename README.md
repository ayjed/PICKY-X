
# PICKY X

Picky X is a mobile card-matching game built with Flutter and Dart.

The project focuses on interactive gameplay, responsive interfaces, and a smooth user experience.


## How to Play

Picky X is a memory-matching game designed to test your concentration and recall.

1. Tap a face-down card to reveal its symbol.
2. Select another card to find its matching pair.
3. Matching cards remain revealed.
4. If the cards do not match, remember their positions and try again.
5. Continue matching pairs to complete the challenge.

Try to finish with fewer moves and improve your personal best.

## Privacy

Read the [Privacy Policy](PRIVACY_POLICY.md) for information about how the app handles data.

## Tech Stack

- Flutter
- Dart
- Shared Preferences for local storage

## Getting Started

1. Clone this repository:

   git clone https://github.com/ayjed/PICKY-X.git

2. Navigate to the project directory:

   cd PICKY-X

3. Install dependencies:

   flutter pub get

4. Run the application:

   flutter run

## Android validation and signing

CI uses Flutter 3.24.5 with the committed lockfile. Pull requests and main
branch builds run Flutter analysis, unit and widget tests,
a debug APK build and a negative signing check. These checks need no upload key.
For local release builds, keep the upload keystore and `android/key.properties`
private. Release builds always require signing.

Before enabling signed CI builds, protect version tags and configure the
`production` environment with required reviewers, restricted tag access and
environment-only secrets `KEYSTORE_BASE64`, `KEY_ALIAS`, `KEY_PASSWORD` and
`STORE_PASSWORD`. Remove any repository-wide copies. Manually dispatch the
workflow on an approved protected `v*` tag with `build_release` enabled.
It uploads signed APK and AAB artifacts to the run without publishing them.

This checkout has no native iOS runner. Native iOS packaging, real-device
restart testing and haptic behaviour require separate verification.

## Developer

Developed by Ayomiposi Akinwumi.
