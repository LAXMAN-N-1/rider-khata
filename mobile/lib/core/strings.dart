/// Centralized English UI strings for Rider Khata v1.
/// Keeping all copy here makes adding Telugu and Hindi straightforward later.
class AppStrings {
  AppStrings._();

  static const String appName = 'Rider Khata';
  static const String tagline = 'Daily earnings, spends & goals for Zomato partners';

  // Splash & Update
  static const String checkingAccount = 'Checking your account...';
  static const String wakingUpServer =
      'Waking up the server — this can take up to a minute';
  static const String serverWakeFailed =
      'Still trying to connect. Tap Try Again when you have a clear signal.';
  static const String tryAgain = 'Try Again';
  static const String tapAnywhereToContinue = 'Tap anywhere to continue';
  static const String updateRequiredTitle = 'Update Required';
  static const String updateRequiredBody =
      'Please update Rider Khata to the latest version to continue.';
  static const String updateAvailableBanner = 'Update available';
  static const String downloadUpdate = 'Download Update';
  static const String updateLaunchError = 'Could not open the update link.';
  static const String retry = 'Retry';

  // Auth
  static const String loginTitle = 'Welcome back, Rider';
  static const String loginSubtitle = 'Sign in with your mobile number';
  static const String registerTitle = 'Create Rider Account';
  static const String registerSubtitle = 'Takes less than 30 seconds';

  static const String nameLabel = 'Full name';
  static const String nameHint = 'e.g. Ramesh Kumar';
  static const String phoneLabel = 'Mobile number';
  static const String phoneHint = '10-digit number (starts with 6-9)';
  static const String zomatoIdLabel = 'Zomato Partner ID';
  static const String zomatoIdHint = 'e.g. ZOM12345';
  static const String passwordLabel = 'Password';
  static const String passwordHint = 'Minimum 6 characters';
  static const String confirmPasswordLabel = 'Confirm password';
  static const String passwordModeLabel = 'Password';
  static const String pinModeLabel = '6-Box PIN';
  static const String pinBoxHint = 'Enter your 6-digit password / PIN';
  static const String forgotPasswordAction = 'Forgot password?';
  static const String resetAccessTitle = 'Reset your access';
  static const String resetAccessSubtitle =
      'Verify with the 6-digit temporary code issued by your admin';
  static const String resetPhoneSubtitle =
      'Enter your registered 10-digit mobile number to request a temporary reset code';
  static const String verifyResetCodeButton = 'Verify & Sign In';
  static const String sendResetRequestButton = 'Prepare Reset Request';
  static const String copyAdminRequest = 'Copy request message';
  static const String copiedAdminRequest = 'Request copied! Send it to your group admin.';

  static const String loginButton = 'Login';
  static const String registerButton = 'Create Account';
  static const String noAccountPrompt = 'New to Rider Khata?';
  static const String createAccountLink = 'Register';
  static const String haveAccountPrompt = 'Already registered?';
  static const String loginLink = 'Login';

  // Auth validation
  static const String errNameRequired = 'Enter your name';
  static const String errPhoneInvalid = 'Enter a valid 10-digit mobile number starting with 6-9';
  static const String errZomatoIdRequired = 'Enter your Zomato Partner ID';
  static const String errPasswordShort = 'Password must be at least 6 characters';
  static const String errPasswordMismatch = 'Passwords do not match';
  static const String errNetwork = 'Cannot reach server. Check your internet and try again.';
  static const String errSessionEnded = 'Session ended, please log in again';

  // Navigation
  static const String navHome = 'Home';
  static const String navIncome = 'Earnings';
  static const String navSpends = 'Spends';
  static const String navTargets = 'Targets';
  static const String navProfile = 'Profile';

  // Orders & Duty
  static const String addOrderTitle = 'Add Order';
  static const String editOrderTitle = 'Edit Order';
  static const String startDutyTitle = 'Start Duty';
  static const String endDutyTitle = 'End Duty';
  static const String daySummaryTitle = 'Day summary';
  static const String fuelMethodExplanation =
      'Full-tank to full-tank method splits fuel by odometer position across segments.';
  static const String appVersionLabel = 'App v1.2.0';

  // Home
  static const String dailyGoal = 'Daily Goal';
  static const String editGoal = 'Edit goal';
  static const String goalDone = 'Goal done!';
  static const String netProfitToday = 'Net Profit Today';
  static const String earned = 'Earned';
  static const String spent = 'Spent';
  static const String kept = 'kept';
  static const String quickAdd = 'Quick Add';
  static const String newQuickAdd = '+ New';
  static const String todaySummary = 'Today';
  static const String last7Days = 'Last 7 days';
  static const String topTargets = 'Top Targets';
  static const String recentSpends = 'Recent Spends';
  static const String todayEmptyNudge = 'No entries logged today yet. Tap + to log your shift or spend.';
  static const String noSpendsYet = 'No spends logged yet';
  static const String noTargetsYet = 'No active targets yet. Add a loan, EMI, or savings goal in Targets.';
  static const String addTarget = 'Add Target';
  static const String editTarget = 'Edit Target';
  static const String setAsideMoney = 'Set aside money';
  static const String completedTargets = 'Completed Targets';
  static const String targetCompletedCelebration = 'Target completed! Great job!';

  // Add / Edit Sheet
  static const String addIncomeTab = 'Income';
  static const String addSpendTab = 'Spend';
  static const String addFuelTab = 'Fuel';
  static const String addEntryTitle = 'Log Entry';
  static const String editIncomeTitle = 'Edit Income';
  static const String editSpendTitle = 'Edit Spend';
  static const String editFuelTitle = 'Edit Fuel Fill';
  static const String fuelAndMileageTitle = 'Fuel & Mileage';
  static const String vehicleSettingsTitle = 'Vehicle Settings';
  static const String fuelEmptyMessage =
      'Fill your tank to full each time for the most accurate mileage.';
  static const String dateLabel = 'Date';
  static const String orderEarningsLabel = 'Order earnings (₹)';
  static const String incentiveLabel = 'Incentive (₹)';
  static const String tipsLabel = 'Tips (₹)';
  static const String ordersCountLabel = 'Orders (optional)';
  static const String hoursWorkedLabel = 'Hours (optional)';
  static const String spendAmountLabel = 'Amount (₹)';
  static const String categoryLabel = 'Reason / Category';
  static const String noteLabel = 'Note (optional)';
  static const String save = 'Save';
  static const String delete = 'Delete';
  static const String cancel = 'Cancel';
  static const String undo = 'Undo';
  static const String edit = 'Edit';

  // Validation & Actions
  static const String errIncomeZero = 'Enter earnings above ₹0 or log hours worked';
  static const String errSpendAmount = 'Enter an amount between ₹1 and ₹99,999';
  static const String errSelectCategory = 'Pick a reason for this spend';
  static const String confirmDeleteTitle = 'Delete this entry?';
  static const String confirmDeleteBody = 'You can undo right after deleting.';
  static const String entrySaved = 'Entry saved';
  static const String entryUpdated = 'Entry updated';
  static const String entryDeleted = 'Entry deleted';
  static const String entryRestored = 'Entry restored';

  // Lists & Profile
  static const String incomeEmptyTitle = 'No income logged yet';
  static const String incomeEmptyBody = 'Tap + to add your first shift earnings.';
  static const String spendsEmptyTitle = 'No spends found';
  static const String spendsEmptyBody = 'Tap + or use Quick Add on Home to log an expense.';
  static const String logout = 'Logout';
  static const String logoutAll = 'Logout from all devices';
  static const String forgotPasswordNote = 'Forgot password? Contact admin to reset it.';
  static const String exportReport = 'Export report';
  static const String themeLabel = 'App theme';

  // Multi-order trip entry
  static const String tripPayoutLabel = 'Trip payout (₹)';
  static const String tripPayoutHint = 'Total for all orders in this trip';
  static const String singleOrderLabel = '1 Order';
  static const String doubleOrderLabel = '2 Orders';
  static const String tripleOrderLabel = '3 Orders';
  static const String totalKmOnlyLabel = 'Total km only';
  static const String totalKmLabel = 'Total (km)';
  static const String pickupKmLabel = 'Pickup (km)';
  static const String dropKmLabel = 'Drop (km)';
  static const String sameAsLastLabel = 'Same as last';
  static const String orderMixTitle = 'Order Mix';

  // Festive & Event Theme
  static const String festiveThemeTitle = 'Festive theme';
  static const String festiveThemeSubtitle = 'Christmas lights, snow & holiday colours';
  static const String festiveSoundsTitle = 'Festive sounds';
  static const String festiveSoundsSubtitle = 'Soft jingle when daily goal is reached';

  // Onboarding
  static const String onboardingTourTitle = '30-second Rider Tour';
  static const String onboardingSkip = 'Skip';
  static const String onboardingNext = 'Next';
  static const String onboardingEnableNotifications = 'Allow Duty Reminders';
  static const String onboardingFinish = 'Start Riding';

  // Ride Buddy (42 curated rider-to-rider lines across 7 calm categories)
  static const String buddyTapHint = 'Tap bike for another note';
  static const String buddyDismissHint = 'Dismiss buddy';

  static const List<String> buddyGreetingMessages = [
    'Hi {name}, ready to roll?',
    'Smooth roads ahead, {name}. Have a steady shift!',
    'Fresh day on the meter, {name}. Ride at your own pace.',
    'Hey {name}, glad to ride along today.',
    'Cool breeze, clear lane — let us take it one order at a time.',
    'Back on the road, {name}. Keep it steady and stress-free.',
  ];

  static const List<String> buddyGoalPaceMessages = [
    'Steady doubles keep your per-km average climbing.',
    'Every logged order tightens your daily pace number.',
    'Small runs add up faster than you think by nightfall.',
    'Good rhythm today — steady orders beat rushing.',
    'One calm shift at a time puts your daily goal in reach.',
    'Even a quiet hour brings you closer to today’s target.',
  ];

  static const List<String> buddyStreakMessages = [
    'Your logging streak is building clean weekly insights.',
    'Consistent days make your week summary crystal clear.',
    'Order mix tracking helps you spot your best-paying trips.',
    'Keep stacking clean days — your numbers tell the real story.',
    'Day-by-day logs take seconds and keep every rupee accounted.',
    'Solid streak, {name}. Small habits win the week.',
  ];

  static const List<String> buddyEndDutyMessages = [
    'Finished your last drop? Close your day when you park.',
    'A quick end-duty check compares orders with Zomato’s total.',
    'Log closing odometer before locking the handle — takes 10 seconds.',
    'Ready to wrap up? Match today’s tally before dinner.',
    'All drops done? Save your closing day entry to lock your net.',
    'Before calling it a night, tap End Duty to see dead km and net.',
  ];

  static const List<String> buddyFuelCareMessages = [
    'Check tyre air once a week — it protects mileage quietly.',
    'Full-tank fills give the sharpest km/l readout on your bike card.',
    'Pause for warm water or chai when waiting between rushes.',
    'Gentle throttle off the signal saves more fuel than you expect.',
    'Keep that petrol bill under 5 seconds with Quick Add + odo.',
    'Smooth braking helps both your brake pads and mileage.',
  ];

  static const List<String> buddyMilestoneMessages = [
    'Daily goal done, {name}! Great hustle on the road today.',
    'Clean numbers today — maybe set a slice aside for a target.',
    'Strong finish! Your weekly net bar just stepped up.',
    'Goal reached! Take a breather before the late rush.',
    'Target money saved today stays yours for tomorrow.',
    'Top pace today, {name} — proud of that clean khata.',
  ];

  static const List<String> buddyRoadSafetyMessages = [
    'Helmet strap tight and mirrors set before pulling out.',
    'Slow into blind turns — no delivery fee beats getting home safe.',
    'Stay visible in dim lanes with a clean headlamp.',
    'Keep an extra bike length behind autos in evening traffic.',
    'Wet patch ahead? Brake straight, never mid-lean.',
    'Stretch your wrists at red lights — long shifts add up.',
  ];

  static List<String> get buddyCategoryAllMessages => [
    ...buddyGreetingMessages,
    ...buddyGoalPaceMessages,
    ...buddyStreakMessages,
    ...buddyEndDutyMessages,
    ...buddyFuelCareMessages,
    ...buddyMilestoneMessages,
    ...buddyRoadSafetyMessages,
  ];
}
