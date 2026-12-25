/// Short, standard cognitive tasks for Flutter, with scoring and
/// personal-baseline trend analysis.
///
/// The tasks are for wellbeing and research use. They are not diagnostic
/// instruments and have not been clinically validated in this form.
library;

export 'src/challenges/challenge_question.dart';
export 'src/challenges/maths_generator.dart';
export 'src/challenges/patterns_generator.dart';
export 'src/challenges/rotation.dart';
export 'src/challenges/switching.dart';
export 'src/challenges/words_generator.dart';
export 'src/models.dart';
export 'src/plain_duration.dart';
export 'src/scoring.dart';
export 'src/sequences.dart';
export 'src/spaced/review_schedule.dart';
export 'src/speed/speed_config.dart';
export 'src/speed/speed_trial.dart';
export 'src/speed/staircase.dart';
export 'src/trend.dart';
export 'src/widgets/choice_challenges.dart';
export 'src/widgets/n_back_task.dart';
export 'src/widgets/reaction_time_task.dart';
export 'src/widgets/speed_task.dart';
export 'src/widgets/stroop_task.dart';
export 'src/widgets/switching_challenge.dart';
export 'src/widgets/task_intro.dart';
export 'src/widgets/trial_interruption.dart'
    show TrialInterruption, screenReaderOn, screenReaderTrialKey;
