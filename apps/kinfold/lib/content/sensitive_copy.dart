// User-facing copy that mentions health, dementia or research findings.
//
// NEEDS HUMAN REVIEW: every string here must be checked by a person
// qualified to review health claims before release.
//
// Rules (enforced by test/claims_test.dart):
// - Any user-facing string containing a restricted word (dementia, prevent,
//   risk, ...) must appear word for word in claims.md, with where it is used
//   and its source.
// - Findings come only from the owner-approved evidence list. Do not
//   strengthen the wording, and always keep the limits.
// - Keep each sentence on one line so the check can match it exactly.

/// One research finding, stated with its limits.
class EvidenceItem {
  const EvidenceItem({
    required this.title,
    required this.finding,
    required this.limits,
    required this.source,
    required this.url,
  });

  final String title;
  final String finding;
  final String limits;
  final String source;
  final String url;
}

const evidenceIntro = [
  'Practise attention, speed and memory, and build everyday habits that support brain health.',
  'Research links these habits with better thinking skills in later life. No app can promise to prevent dementia.',
  'Here is what the research says, including what it does not show.',
];

const evidenceItems = [
  EvidenceItem(
    title: 'Combining several habits',
    finding: 'The World Health Organization (2026) conditionally supports tailored programmes that combine several habits, with moderate to high certainty. Physical activity has a strong recommendation. Cognitive training may be offered, with low certainty. Supplements are not recommended for people without a deficiency.',
    limits: 'This guidance is about lowering risk across groups of people. It is not a guarantee for any one person.',
    source: 'WHO guidelines, 2nd edition',
    url: 'https://www.who.int/publications/i/item/9789240123557',
  ),
  EvidenceItem(
    title: 'Factors that can be changed',
    finding: 'About 45% of dementia cases worldwide are linked to 14 factors that can be changed, including hearing loss, high LDL cholesterol, high blood pressure, inactivity, smoking and isolation.',
    limits: 'This is an estimate for whole populations. It assumes the factors are causes and could be removed.',
    source: 'Lancet Commission, 2024',
    url: 'https://doi.org/10.1016/S0140-6736(24)01296-0',
  ),
  EvidenceItem(
    title: 'A structured lifestyle programme',
    finding: 'In the US POINTER study of 2,111 older adults at risk, a structured programme of exercise, diet, cognitive and social challenge and health monitoring improved thinking more than a self-guided version.',
    limits: 'Both groups improved and there was no untreated group. It measured thinking skills, not dementia.',
    source: 'JAMA, 2025',
    url: 'https://jamanetwork.com/journals/jama/fullarticle/2837046',
  ),
  EvidenceItem(
    title: 'Online coaching',
    finding: 'In the Maintain Your Brain study of 6,104 adults aged 55 to 77, personalised online coaching improved thinking scores more than information alone over three years.',
    limits: 'The difference was modest (0.18 z-score), and it measured thinking skills, not dementia.',
    source: 'Nature Medicine, 2025',
    url: 'https://pubmed.ncbi.nlm.nih.gov/39875685/',
  ),
  EvidenceItem(
    title: 'Speed training',
    finding: 'In the ACTIVE study, people given adaptive speed training plus booster sessions had a 25% lower rate of dementia diagnosis over 20 years (hazard ratio 0.75, 95% confidence interval 0.59 to 0.95; 40% diagnosed compared with 49% in the control group).',
    limits: 'This was a subgroup result. Speed training as a whole, memory training and reasoning training showed no significant effect. Independent experts say it does not prove prevention. Kinfold\'s schedule, exercises and phone format have not been tested.',
    source:
        'Johns Hopkins Medicine, 2026; Science Media Centre expert reaction',
    url: 'https://www.hopkinsmedicine.org/news/newsroom/news-releases/2026/02/cognitive-speed-training-linked-to-lower-dementia-incidence-up-to-20-years-later',
  ),
  EvidenceItem(
    title: 'Working memory training',
    finding: 'Working memory training makes older adults better at the trained tasks, with little carry-over to other thinking skills.',
    limits:
        'This applies most closely to mental maths and number-holding games.',
    source: 'Sala and colleagues, 2019',
    url: 'https://livrepository.liverpool.ac.uk/3061251/1/Sala_et_al_2019_Intelligence.pdf',
  ),
  EvidenceItem(
    title: 'Recalling, not just looking',
    finding: 'Actively recalling pictures helps older adults remember them better than looking at them again. Spacing out practice helps with names and faces.',
    limits: 'These were small studies of memory for the practised material, not dementia.',
    source: 'Retrieval and spacing studies',
    url: 'https://pubmed.ncbi.nlm.nih.gov/35372838/',
  ),
  EvidenceItem(
    title: 'Learning something new',
    finding: 'In the Synapse Project, older adults who learned photography or quilting for about 16 hours a week over three months improved their memory for events.',
    limits:
        'This was a heavy time commitment, and it did not measure dementia.',
    source: 'Psychological Science, 2014',
    url: 'https://pubmed.ncbi.nlm.nih.gov/24214244/',
  ),
];

/// "Worried about your memory?" Always available from Today. Never shown
/// because of scores.
const memoryConcernParagraphs = [
  'Everyone forgets things sometimes. Memory can be affected by many things, including stress, poor sleep, low mood, hearing or eyesight problems, some medicines and other health conditions. Some of these are treatable.',
  'If you, or people close to you, have noticed changes in your memory that worry you, speak to your GP. It is always fine to ask.',
  'Kinfold cannot tell you whether anything is wrong. Your results in Kinfold show how you are doing at each exercise, nothing more. Scores go up and down with sleep, stress, screen size and time of day.',
];
