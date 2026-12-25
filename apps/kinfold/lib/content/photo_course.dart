/// An eight-week beginner photography course. Each week has one idea and
/// one thing to try with Photo of the day.
class CourseWeek {
  const CourseWeek({
    required this.number,
    required this.title,
    required this.idea,
    required this.tryThis,
  });

  final int number;
  final String title;
  final String idea;
  final String tryThis;
}

const photoCourse = [
  CourseWeek(
    number: 1,
    title: 'Notice the light',
    idea:
        'Light changes how a place looks. Morning light is soft and low; '
        'midday light is bright and makes strong shadows.',
    tryThis:
        'Photograph the same spot twice this week, at two different times '
        'of day.',
  ),
  CourseWeek(
    number: 2,
    title: 'Fill the frame',
    idea:
        'Get closer than feels natural. When the subject fills the picture, '
        'there is less to distract the eye.',
    tryThis: 'Take a photo where one thing fills almost the whole picture.',
  ),
  CourseWeek(
    number: 3,
    title: 'Off to one side',
    idea:
        'Imagine the picture split into three, across and down. Placing '
        'the subject on one of those lines often looks more relaxed than '
        'the middle.',
    tryThis: 'Put the main subject off to one side, not in the centre.',
  ),
  CourseWeek(
    number: 4,
    title: 'Look for lines',
    idea: 'Paths, fences, rivers and roads lead the eye into a picture.',
    tryThis: 'Find a line that leads from the edge of the picture inwards.',
  ),
  CourseWeek(
    number: 5,
    title: 'Small details',
    idea:
        'Textures and small things are easy to walk past: bark, a door '
        'handle, raindrops, stitching.',
    tryThis: 'Photograph a detail you would normally not notice.',
  ),
  CourseWeek(
    number: 6,
    title: 'Colour',
    idea:
        'One strong colour against a quiet background stands out. So do '
        'colours that repeat.',
    tryThis: 'Choose a colour for the week and find it in three places.',
  ),
  CourseWeek(
    number: 7,
    title: 'People and places',
    idea: 'A person in a place tells a story. Ask first, and take your time.',
    tryThis:
        'Photograph someone you know doing something they enjoy, with '
        'their permission.',
  ),
  CourseWeek(
    number: 8,
    title: 'A small series',
    idea: 'A few photos on one subject can say more than one photo alone.',
    tryThis:
        'Take three photos of one subject this week: far away, closer, '
        'and a detail.',
  ),
];
