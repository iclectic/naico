/// A time in milliseconds as plain words for the person, such as
/// "about 1.5 seconds".
///
/// Times are stored and scored in milliseconds; this is only for what the
/// person reads or hears. Under 10 seconds it gives one decimal place
/// ("about 0.2 seconds", "about 1.5 seconds"), dropping a trailing ".0"
/// ("about 1 second", "about 2 seconds"). From 10 seconds it gives whole
/// seconds ("about 12 seconds"). Anything that rounds to 0.0, including a
/// negative time, reads "under 0.1 seconds", and a time that is not a
/// finite number reads "not known".
///
/// With [sentenceStart] the first letter is a capital, for text that
/// starts with the time.
String plainSeconds(num ms, {bool sentenceStart = false}) {
  final text = _plainSeconds(ms);
  if (!sentenceStart) return text;
  return text[0].toUpperCase() + text.substring(1);
}

String _plainSeconds(num ms) {
  if (!ms.isFinite) return 'not known';
  // Rounded to tenths first, so that 9.96 seconds reads "about 10 seconds"
  // rather than "about 10.0 seconds".
  final tenths = (ms / 100).round();
  if (tenths <= 0) return 'under 0.1 seconds';
  if (tenths == 10) return 'about 1 second';
  if (tenths >= 100) return 'about ${(ms / 1000).round()} seconds';
  final whole = tenths ~/ 10;
  final decimal = tenths % 10;
  return decimal == 0
      ? 'about $whole seconds'
      : 'about $whole.$decimal seconds';
}
