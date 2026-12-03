# Tourneez

Tourneez is a Flutter app for creating and running local sports tournaments and leagues. Organizers manage teams, venues, fixtures, and scores on their own device. Parents, coaches, and referees use a separate app and a code from the league.

## 2a) How to access the current prototype of your computational artifact

Parents, coaches, and referees open the family app on the web:

**https://mrmcwrong.github.io/Tourneez/**

That address loads in a browser. On a phone, add it to the home screen, or install the Android app:

**https://mrmcwrong.github.io/Tourneez/TourneezFamily.apk**

A parent uses an 8-letter parent code. A coach uses a 9-letter coach code. Each referee has their own 10-letter referee code. Parent and coach codes are edited in team settings, and referee codes in each referee's details on the Referees screen. The family app only shows that team, or that one referee's games.

The league app is the Flutter project in this repository. Organizers run it locally and can still preview the parent, coach, and referee screens with **View as**. The source is also on GitHub:

**https://github.com/mrmcwrong/Tourneez**

To access the league app:

1. Open the repository in a browser to browse the source, issues, and commit history.
2. Download a ZIP from the green **Code** button, or clone it with Git:

```bash
git clone https://github.com/mrmcwrong/Tourneez.git
cd Tourneez
```

The runnable prototype is the Flutter project in this repository. After cloning, follow section 2b to install dependencies and launch the app on Windows, Chrome, or a connected device.

## 2b) How to install and run your current prototype of your computational artifact

### Prerequisites

- [Git](https://git-scm.com/)
- [Flutter](https://docs.flutter.dev/get-started/install) with Dart **3.11 or newer** (the version that ships with a current Flutter stable SDK)
- A target platform toolchain:
  - **Windows desktop:** Visual Studio with the “Desktop development with C++” workload
  - **Web:** Google Chrome
  - **Android:** Android Studio / an Android emulator or USB-connected phone
  - **iOS:** Xcode (macOS only)

Confirm Flutter can see a device:

```bash
flutter doctor
flutter devices
```

### Install

```bash
git clone https://github.com/mrmcwrong/Tourneez.git
cd Tourneez
flutter pub get
```

### Run

From the project root, start the prototype on any listed device:

```bash
flutter run
```

To pick a platform explicitly:

```bash
flutter run -d windows
flutter run -d chrome
flutter run -d android
```

The family app (parents, coaches, and referees) is a separate entry point:

```bash
flutter run -t lib/main_portal.dart
```

The first Windows or Android build can take several minutes. After that, the app opens on the home screen. Create teams and venues, then start a tournament to use schedule, scores, and standings.

Optional checks:

```bash
flutter analyze
flutter test
```