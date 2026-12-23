/// Centralized English UI strings for Rider Khata v1.
/// Keeping all copy here makes adding Telugu and Hindi straightforward later.
class AppStrings {
  AppStrings._();

  static const String appName = 'Rider Khata';
  static const String tagline = 'Daily earnings, spends & goals for Zomato partners';

  // Splash & Update
  static const String checkingAccount = 'Checking your account...';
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
}
