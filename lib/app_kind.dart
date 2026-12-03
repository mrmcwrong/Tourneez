/// Which install is running. The family entry point sets [portal] before
/// `runApp`, so a parent build cannot grow league-office powers by flipping
/// a saved role.
class AppKind {
  static bool portal = false;

  /// Public family site. Parents, coaches, and referees open this in a browser.
  static const familyWebUrl = 'https://mrmcwrong.github.io/Tourneez/';

  /// Published read-only snapshot the family app downloads. Codes unlock one
  /// slice; the file itself does not contain plaintext schedules.
  static const snapshotUrl =
      'https://mrmcwrong.github.io/Tourneez/snapshot.json';

  static const androidDownloadUrl =
      'https://mrmcwrong.github.io/Tourneez/TourneezFamily.apk';
}
