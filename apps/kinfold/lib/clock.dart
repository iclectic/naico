/// The time now, for everything in Kinfold that depends on the day: what
/// counts as today and this week, which recall cards are due, which
/// challenge is shown and when a story was told.
///
/// Always [DateTime.now] in the app. Tests set [AppClock.now] to move the
/// whole app to another day, as a person would by coming back tomorrow.
abstract final class AppClock {
  static DateTime Function() now = DateTime.now;
}
