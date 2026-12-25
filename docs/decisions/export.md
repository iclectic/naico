# Copy my data

**Question:** should **Copy my data** keep using the clipboard?

**Today:** it copies everything (except the photos themselves) as text to
the clipboard. Other apps can read the clipboard, and older phones show no
warning.

**Options**

1. **Keep the clipboard.** No dependency.
2. **Share a file.** Write a JSON file and open the share sheet, so the
   person chooses where it goes (email to themselves, Files, Drive). Needs
   a share package (a new dependency).
3. **Save a file to the phone** without sharing. Needs a file-saving
   package and is harder to find afterwards.

**Recommendation:** option 2, and include the photos in a zip file so the
copy is complete.

**Needs:** approval for the dependency.

**Decided (25 December 2026):** option 2, with photos. **Share a copy of
my data** makes `kinfold-my-data-YYYY-MM-DD.zip` (the JSON, every photo
file and a plain-English `README.txt`) and opens the share sheet;
**Copy as text** stays as a second choice for anyone who cannot share a
file, and says that other apps can read the clipboard. New dependencies:
`share_plus` 13.3.1 (the share sheet; on the web, the Web Share API or a
download) and `archive` 4.8.0 (the zip, in Dart only). The zip is deleted
from the temporary folder after sharing. See
[your-data-format.md](../your-data-format.md).
