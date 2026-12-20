/// Arabic copy used by the game UI.
///
/// Centralised so tests and widgets share one source of truth.
abstract final class GameStrings {
  static const String appName = 'Logic9';
  static const String gameName = 'سودوكو';

  // Header and navigation.
  static const String settings = 'الإعدادات';
  static const String close = 'إغلاق';
  static const String back = 'رجوع';

  // Start screen.
  static const String startTagline = 'اختبر تفكيرك';
  static const String challengeTitle = 'اختر مستوى التحدي';
  static const String generationFailed = 'تعذّر تجهيز اللغز. حاول مرة أخرى.';

  static const String easyLevel = 'سهل';
  static const String easyDescription = 'بداية ممتعة';
  static const String easyChallenge = 'سهل — بداية ممتعة';

  static const String mediumLevel = 'متوسط';
  static const String mediumDescription = 'تحدٍ متوازن';
  static const String mediumChallenge = 'متوسط — تحدٍ متوازن';

  static const String hardLevel = 'صعب';
  static const String hardDescription = 'اختبر مهاراتك';
  static const String hardChallenge = 'صعب — اختبر مهاراتك';

  static const String expertLevel = 'خبير';
  static const String expertDescription = 'تحدٍ للعقول القوية';
  static const String expertChallenge = 'خبير — تحدٍ للعقول القوية';

  // Info bar.
  static const String difficulty = 'المستوى';
  static const String time = 'الوقت';
  static const String hintsUsed = 'التلميحات';

  // Controls.
  static const String hint = 'تلميح';
  static const String undo = 'تراجع';
  static const String redo = 'إعادة';
  static const String clear = 'مسح';
  static const String resume = 'متابعة';
  static const String pause = 'إيقاف مؤقت';
  static const String newGame = 'لعبة جديدة';
  static const String cancel = 'إلغاء';
  static const String retry = 'إعادة المحاولة';
  static const String startGame = 'ابدأ اللعبة';

  // Settings.
  static const String difficultySection = 'مستوى الصعوبة';
  static const String newGameConfirmTitle = 'بدء لعبة جديدة؟';
  static const String newGameConfirmMessage =
      'سيُستبدل تقدمك الحالي بعد نجاح توليد اللغز الجديد.';
  static const String confirmStart = 'ابدأ';

  // Board and play states.
  static const String generating = 'جارٍ تحضير اللغز…';
  static const String pausedTitle = 'اللعبة متوقفة';
  static const String pausedMessage = 'خذ وقتك، وتابع عندما تكون جاهزًا.';
  static const String completedTitle = 'أحسنت، أكملت اللغز.';
  static const String noGame = 'لا توجد لعبة بعد.';
  static const String selectCell = 'اختر خلية للبدء.';
  static const String givenCell = 'هذه خلية أصلية لا يمكن تعديلها.';
  static const String editableCell = 'يمكنك تغيير الرقم أو مسحه.';
  static const String chooseDigit = 'اختر رقمًا من لوحة الأرقام.';
  static const String hintApplied = 'تم كشف خلية صحيحة.';
  static const String wrongDigit = 'هذا الرقم غير صحيح.';
  static const String retryHint = 'يمكنك المحاولة مرة أخرى.';

  // Completion screen.
  static const String mistakes = 'الأخطاء';
  static const String winTitle = 'أكملت اللغز!';
  static const String winMessage = 'عمل هادئ رائع، هل تبدأ لغزًا جديدًا؟';
  static const String newPuzzle = 'لغز جديد';
  static const String chooseDifficulty = 'اختيار الصعوبة';
  static const String completionSummary = 'أحسنت الإنجاز';
}
