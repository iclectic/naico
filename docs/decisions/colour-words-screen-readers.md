# Colour Words with a screen reader

**Question:** how should Colour Words work for someone using TalkBack or
VoiceOver?

**Today:** the task is to name the ink colour of a word, not the word
itself. A screen reader says "The word red in blue ink", which names the
ink, so the answer is given away and the exercise does nothing for that
person. Leaving the ink out would make the task impossible.

**Options**

1. **Hide Colour Words when a screen reader is on**, with a short note in
   Exercises explaining why, and leave it out of sessions for that person.
2. **An audio version**: a word spoken in a voice that does not match it
   (for example "high" said in a low voice). This needs recorded audio and
   its own testing.
3. **Leave it as it is**, and say in the exercise description that it is a
   visual exercise.

**Recommendation:** option 1 now (Flutter reports whether a screen reader
is on), then consider option 2 with people who use screen readers.

**Needs:** a decision, then a small change to the exercise list and the
standard session.
