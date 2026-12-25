# App icon

**Question:** what should Kinfold's icon look like?

**Today:** the app shipped with Flutter's own logo as its icon, which
cannot be used in the stores. It now has an original placeholder: a photo
card with a folded corner, in Kinfold's green and cream. It is drawn by
`tool/make_icons.py`, which writes every Android, iOS and web size.

**Options**

1. Keep the placeholder.
2. Commission a designer, ideally once the name is final (a "Kinfold"
   trademark search is still to do).

**Recommendation:** option 2 before release; the placeholder is fine for
testing.

**Needs:** the owner's choice of name and branding. A new icon only needs
the 1024 × 1024 artwork; the script can be adapted to resize it.
