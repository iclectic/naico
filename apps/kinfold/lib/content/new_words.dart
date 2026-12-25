/// Words for "Learn a new word" recall cards.
///
/// Real English words that many adults may not have met, each with a
/// plain-English meaning and an example sentence. The meanings and
/// examples are written for Kinfold, not copied from a dictionary, so no
/// licence is needed.
///
/// Words are offered in this order, one new word a day at most. Never
/// change a word once released: its recall card id is built from it. To
/// retire a word, remove it; its card then goes at the next sync.
library;

/// One word, its meaning and an example of it in use.
class NewWord {
  const NewWord(this.word, this.meaning, this.example);

  /// Lower case, one word, no colons.
  final String word;

  /// No more than 12 words, in plain British English.
  final String meaning;

  /// A short sentence using the word.
  final String example;
}

/// The word called [word], or null if there is none.
NewWord? newWordNamed(String word) => _byWord[word];

final _byWord = {for (final w in newWords) w.word: w};

const newWords = [
  NewWord(
    'petrichor',
    'The pleasant, earthy smell when rain falls on dry ground.',
    'After the shower, the garden was full of petrichor.',
  ),
  NewWord(
    'susurrus',
    'A soft whispering or rustling sound.',
    'We listened to the susurrus of the reeds by the river.',
  ),
  NewWord(
    'apricity',
    "The warmth of the sun on a cold winter's day.",
    'We sat on the bench and enjoyed the apricity.',
  ),
  NewWord(
    'crepuscular',
    'To do with twilight, or out and about at dusk.',
    'Bats are crepuscular, so look for them as the light fades.',
  ),
  NewWord(
    'halcyon',
    'Calm, happy and peaceful, often said of times gone by.',
    'She spoke fondly of the halcyon summers by the sea.',
  ),
  NewWord(
    'ephemeral',
    'Lasting for only a very short time.',
    'The frost ferns on the window were ephemeral and gone by nine.',
  ),
  NewWord(
    'sonorous',
    'Deep, full and pleasantly rich in sound.',
    'The sonorous bells rang out across the valley.',
  ),
  NewWord(
    'mellifluous',
    'Sweet and smooth to listen to.',
    'His mellifluous voice made the reading a joy.',
  ),
  NewWord(
    'gloaming',
    'The soft half-light of evening, just after sunset.',
    'We strolled home through the gloaming.',
  ),
  NewWord(
    'bucolic',
    'To do with the pleasant side of country life.',
    'The painting showed a bucolic scene of sheep and hedgerows.',
  ),
  NewWord(
    'sanguine',
    'Cheerful and hopeful about how things will turn out.',
    'He was sanguine about the weather for the village fete.',
  ),
  NewWord(
    'serendipity',
    'Finding something good by happy chance.',
    'By serendipity, we bumped into old friends at the station.',
  ),
  NewWord(
    'quintessential',
    'Being the perfect example of something.',
    'Scones with jam and cream are the quintessential afternoon tea.',
  ),
  NewWord(
    'lugubrious',
    'Looking or sounding mournful in a slightly comic way.',
    'The basset hound gave us a lugubrious look.',
  ),
  NewWord(
    'effervescent',
    'Bubbly, fizzy, or full of lively high spirits.',
    'Her effervescent laugh filled the kitchen.',
  ),
  NewWord(
    'ebullient',
    'Cheerful and bursting with energy.',
    'The ebullient host greeted everyone at the door.',
  ),
  NewWord(
    'perambulate',
    'To walk about at an easy, unhurried pace.',
    'We like to perambulate around the park on Sundays.',
  ),
  NewWord(
    'sobriquet',
    'A nickname.',
    'Grandad earned the sobriquet of chief tea maker.',
  ),
  NewWord(
    'murmuration',
    'A huge flock of starlings swirling together in the sky.',
    'We watched a murmuration over the pier at dusk.',
  ),
  NewWord(
    'zephyr',
    'A soft, gentle breeze.',
    'A zephyr stirred the curtains by the open window.',
  ),
  NewWord(
    'verdant',
    'Green and lush with grass or plants.',
    'The verdant hills glowed after the rain.',
  ),
  NewWord(
    'lambent',
    'Softly glowing or flickering.',
    'The lambent candlelight made the room feel cosy.',
  ),
  NewWord(
    'palimpsest',
    'Something reused that still shows traces of its past.',
    'The old wall was a palimpsest of faded painted signs.',
  ),
  NewWord(
    'sesquipedalian',
    'Fond of very long words, or being a very long word.',
    'The sesquipedalian speech made the whole hall smile.',
  ),
  NewWord(
    'ineffable',
    'Too wonderful to put into words.',
    'The view from the hilltop was ineffable.',
  ),
  NewWord(
    'zenith',
    'The highest point of something.',
    'At midday the sun was near its zenith.',
  ),
  NewWord(
    'penumbra',
    'The partly shaded edge around a shadow.',
    'The lamp cast a soft penumbra across the table.',
  ),
  NewWord(
    'cynosure',
    'Something or someone that everyone looks at.',
    'The birthday cake was the cynosure of the party.',
  ),
  NewWord(
    'quotidian',
    'Ordinary and everyday.',
    'She found pleasure in quotidian jobs like hanging out the washing.',
  ),
  NewWord(
    'dulcet',
    'Sweet and soothing to hear.',
    'The dulcet notes of a flute drifted through the window.',
  ),
  NewWord(
    'sylvan',
    'To do with woods and trees.',
    'We had our picnic in a sylvan glade.',
  ),
  NewWord(
    'riparian',
    'To do with the banks of a river.',
    'Riparian willows lined the towpath.',
  ),
  NewWord(
    'aestival',
    'To do with summer.',
    'The aestival evenings stayed light until ten.',
  ),
  NewWord(
    'hibernal',
    'To do with winter.',
    'The hibernal garden had a quiet beauty of its own.',
  ),
  NewWord(
    'vernal',
    'To do with spring.',
    'Vernal sunshine brought out the daffodils.',
  ),
  NewWord(
    'inglenook',
    'A snug corner beside a large open fireplace.',
    'We sat in the inglenook with mugs of cocoa.',
  ),
  NewWord(
    'gallimaufry',
    'A jumbled mixture of all sorts of things.',
    'The jumble sale was a gallimaufry of odds and ends.',
  ),
  NewWord(
    'hullabaloo',
    'A noisy fuss or commotion.',
    'There was a hullabaloo when the goat got into the garden.',
  ),
  NewWord(
    'kerfuffle',
    'A fuss or bit of bother, often over little.',
    'There was a kerfuffle over who had the last biscuit.',
  ),
  NewWord(
    'bumbershoot',
    'A playful word for an umbrella.',
    'Take your bumbershoot, as it looks like rain.',
  ),
  NewWord(
    'lollygag',
    'To dawdle or idle time away.',
    'We would lollygag by the duck pond on warm afternoons.',
  ),
  NewWord(
    'mizzle',
    'Very fine rain, somewhere between mist and drizzle.',
    'A light mizzle settled over the moors.',
  ),
  NewWord(
    'syzygy',
    'When three bodies in space line up, like Sun, Moon and Earth.',
    'A syzygy of Sun, Moon and Earth brings the biggest tides.',
  ),
  NewWord(
    'tintinnabulation',
    'The ringing or tinkling of bells.',
    'The tintinnabulation from the church tower filled the square.',
  ),
  NewWord(
    'fulgent',
    'Shining brightly.',
    'The fulgent sunrise lit up the whole bay.',
  ),
  NewWord(
    'gossamer',
    "Very light and fine, like a spider's thread.",
    'Gossamer threads sparkled with dew on the hedge.',
  ),
  NewWord(
    'ambrosial',
    'Delicious to taste or lovely to smell.',
    'An ambrosial scent drifted from the bakery.',
  ),
  NewWord(
    'redolent',
    'Smelling of something, or bringing it to mind.',
    'The kitchen was redolent of cinnamon and oranges.',
  ),
  NewWord(
    'euphonious',
    'Pleasing to the ear.',
    'The euphonious birdsong woke us gently.',
  ),
  NewWord(
    'limpid',
    'Clear and see-through, like still water.',
    'We paddled in the limpid stream.',
  ),
  NewWord(
    'peripatetic',
    'Moving from place to place, often for work.',
    'The peripatetic piano teacher visited three schools a week.',
  ),
  NewWord(
    'insouciant',
    'Relaxed and carefree.',
    'He gave an insouciant wave and strolled off.',
  ),
  NewWord(
    'raconteur',
    'Someone who tells stories in an entertaining way.',
    'Uncle Joe was a fine raconteur at Sunday lunch.',
  ),
  NewWord(
    'bonhomie',
    'Cheerful, easy friendliness.',
    'The bonhomie at the summer fete was lovely to see.',
  ),
  NewWord(
    'convivial',
    'Friendly and lively, good for company.',
    'We spent a convivial evening at the pub quiz.',
  ),
  NewWord(
    'bibliophile',
    'A person who loves books.',
    'The bibliophile filled every shelf with novels.',
  ),
  NewWord(
    'wassail',
    'A spiced festive drink, or to go carol singing.',
    'The neighbours came to wassail with mulled cider.',
  ),
  NewWord(
    'sough',
    'The soft sighing sound of wind in trees.',
    'We heard the sough of the wind in the pines.',
  ),
  NewWord(
    'fettle',
    'Condition or state, as in fine fettle.',
    'The old bicycle was in fine fettle after a polish.',
  ),
  NewWord(
    'clement',
    'Mild and pleasant, usually said of weather.',
    'We hoped for clement weather for the picnic.',
  ),
  NewWord(
    'palaver',
    'A lot of fuss and bother.',
    'Getting the deckchairs out was a real palaver.',
  ),
  NewWord(
    'scintilla',
    'A tiny trace or amount.',
    'There was not a scintilla of cloud in the sky.',
  ),
  NewWord(
    'vespertine',
    'To do with the evening, or active in the evening.',
    'Vespertine moths gathered at the lit window.',
  ),
  NewWord(
    'matutinal',
    'To do with the morning.',
    'Our matutinal stroll sets us up for the day.',
  ),
  NewWord(
    'aplomb',
    'Calm self-assurance, especially in a tricky moment.',
    'She handled the burnt toast with great aplomb.',
  ),
  NewWord('alfresco', 'In the open air.', 'We ate alfresco on the patio.'),
  NewWord(
    'hinterland',
    'The land lying behind a coast or river.',
    'We explored the hinterland behind the harbour.',
  ),
  NewWord(
    'jocund',
    'Cheerful and light-hearted.',
    'The jocund band played on the bandstand.',
  ),
  NewWord(
    'firmament',
    'The sky, or the heavens.',
    'Stars filled the firmament above the field.',
  ),
  NewWord(
    'cornucopia',
    'An abundant supply of good things.',
    'The market stall was a cornucopia of fruit.',
  ),
  NewWord(
    'pernickety',
    'Fussy about small details.',
    'He is pernickety about how the tea is made.',
  ),
  NewWord(
    'gallivant',
    'To go about enjoying yourself.',
    'They love to gallivant around the coast in their camper van.',
  ),
  NewWord(
    'fug',
    'A warm, stuffy atmosphere in a room.',
    'We opened a window to clear the fug.',
  ),
];
