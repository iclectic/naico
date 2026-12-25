import 'package:material_ui/material_ui.dart';

/// A page or section title that screen readers announce as a heading, so
/// TalkBack and VoiceOver users can move from one section to the next.
///
/// AppBar titles are headings already; use this for titles in the page.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.style, this.textAlign});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: style, textAlign: textAlign),
  );
}
