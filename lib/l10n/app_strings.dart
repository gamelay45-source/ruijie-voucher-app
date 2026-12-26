import '../api/ruijie_api.dart';
import '../services/portal_service.dart';
import '../state/app_state.dart';

/// All UI copy in English and Myanmar. Getters keep call sites typo-safe.
class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  bool get isMy => lang == 'my';
  String _t(String en, String my) => isMy ? my : en;

  // Brand / language
  String get appName => 'KG Master';
  String get appTagline => _t(
    'Ruijie Cloud Voucher Manager',
    'Ruijie Cloud ဗောက်ချာ စီမံခန့်ခွဲမှု',
  );
  String get languageToggleLabel => isMy ? 'English' : 'မြန်မာ';

  // Login
  String get heroTitle => _t(
    'Manage your WiFi vouchers anywhere',
    'WiFi ဗောက်ချာများကို နေရာမရွေး စီမံခန့်ခွဲပါ',
  );
  String get heroSubtitle => _t(
    'Connect Ruijie Cloud to generate vouchers, print A4 PDFs and keep an eye on online users.',
    'Ruijie Cloud နှင့် ချိတ်ဆက်ပြီး ဗောက်ချာထုတ်ယူခြင်း၊ A4 PDF ပရင့်ထုတ်ခြင်းနှင့် အွန်လိုင်းအသုံးပြုသူများကို စောင့်ကြည့်ခြင်းတို့ ပြုလုပ်နိုင်ပါသည်။',
  );
  String get modeEmail => _t('Email & Password', 'အီးမေးလ်နှင့် စကားဝှက်');
  String get modeAppId => _t('App ID & Secret', 'App ID နှင့် Secret');
  String get modeToken => _t('Access Token', 'Access Token');
  String get fieldEmail => _t('Email address', 'အီးမေးလ်');
  String get fieldPassword => _t('Password', 'စကားဝှက်');
  String get emailHint => 'name@example.com';
  String get fieldAppId => 'App ID';
  String get fieldAppSecret => 'App Secret';
  String get fieldAccessToken => 'Access Token';
  String get fieldCloudServer => _t('Cloud server', 'Cloud ဆာဗာ');
  String get tokenHint => _t(
    'Paste your Ruijie Cloud access token',
    'Ruijie Cloud access token ကို ဤနေရာတွင် ထည့်ပါ',
  );
  String get serverHint => 'https://cloud-as.ruijienetworks.com';
  String get connect =>
      _t('Connect to Ruijie Cloud', 'Ruijie Cloud ချိတ်ဆက်မယ်');
  String get connecting => _t('Connecting…', 'ချိတ်ဆက်နေသည်…');
  String get secureNote => _t(
    'Email, password and session are encrypted on this device.',
    'အီးမေးလ်၊ စကားဝှက်နှင့် session များကို ဤဖုန်းပေါ်တွင် encrypt လုပ်ပြီး သိမ်းဆည်းထားပါသည်။',
  );
  String get emailModeNote => _t(
    'Signs in with your Ruijie Cloud account for vouchers, online users and device blocking.',
    'ဗောက်ချာ၊ အွန်လိုင်းအသုံးပြုသူများနှင့် စက်ပိတ်ဆို့ခြင်းအတွက် သင့် Ruijie Cloud အကောင့်ဖြင့် ဝင်ရောက်ပါသည်။',
  );
  String get fillFields => _t(
    'Please fill in all required fields.',
    'လိုအပ်သော အချက်အလက်များကို ဖြည့်စွက်ပါ။',
  );
  String get invalidEmail =>
      _t('Enter a valid email address.', 'မှန်ကန်သော အီးမေးလ်လိပ်စာ ထည့်ပါ။');

  // Navigation
  String get navVouchers => _t('Vouchers', 'ဗောက်ချာ');
  String get navGenerate => _t('Generate', 'ထုတ်ယူရန်');
  String get navUsers => _t('Online', 'အွန်လိုင်း');
  String get navSettings => _t('Settings', 'ဆက်တင်');

  // Sites / shared
  String get selectSite => _t('Select site', 'ဆိုဒ်ရွေးပါ');
  String get sites => _t('Sites', 'ဆိုဒ်များ');
  String get noSites =>
      _t('No sites found for this account.', 'ဤအကောင့်အတွက် ဆိုဒ် မတွေ့ပါ။');
  String get loading => _t('Loading…', 'ဖတ်ယူနေသည်…');
  String get loadingSession =>
      _t('Connecting to Ruijie Cloud…', 'Ruijie Cloud နှင့် ချိတ်ဆက်နေသည်…');
  String get loadFailed => _t('Could not load data', 'အချက်အလက် ဖတ်ယူ၍ မရပါ');
  String get retry => _t('Retry', 'ထပ်စမ်းပါ');
  String get refresh => _t('Refresh', 'ပြန်ဖတ်မယ်');
  String get copy => _t('Copy', 'ကူးယူ');
  String get copied => _t('Copied to clipboard', 'ကလစ်ဘုတ်သို့ ကူးယူပြီးပါပြီ');
  String get close => _t('Close', 'ပိတ်');
  String get cancel => _t('Cancel', 'ပယ်ဖျက်');
  String get confirm => _t('Confirm', 'အတည်ပြု');
  String get save => _t('Save', 'သိမ်းမယ်');
  String get ok => _t('OK', 'အိုကေ');

  // Vouchers
  String get vouchersTitle => _t('Vouchers', 'ဗောက်ချာများ');
  String get vouchersSubtitle => _t(
    'Generated batches and cloud vouchers',
    'ထုတ်ထားသော အသုတ်များနှင့် Cloud ဗောက်ချာများ',
  );
  String get tabGenerated => _t('Generated', 'ထုတ်ထားသည်');
  String get tabCloud => 'Cloud';
  String get searchVouchers =>
      _t('Search code or package', 'ကုဒ် သို့မဟုတ် ပက်ကေ့ချ် ရှာရန်');
  String get noVouchersTitle => _t('No vouchers yet', 'ဗောက်ချာ မရှိသေးပါ');
  String get noVouchersHint => _t(
    'Generate a batch from the Generate tab, or load existing vouchers from Ruijie Cloud.',
    'ထုတ်ယူရန် tab မှ ဗောက်ချာအသစ်ထုတ်ပါ သို့မဟုတ် Ruijie Cloud မှ လက်ရှိဗောက်ချာများကို ဖတ်ယူပါ။',
  );
  String get noGeneratedHint => _t(
    'New vouchers you generate will appear here, ready to print as an A4 PDF.',
    'သင်ထုတ်ယူသော ဗောက်ချာအသစ်များသည် ဤနေရာတွင် ပေါ်လာပြီး A4 PDF အဖြစ် ပရင့်ထုတ်နိုင်ပါမည်။',
  );
  String get noSearchResults =>
      _t('No matching vouchers', 'ကိုက်ညီသော ဗောက်ချာ မတွေ့ပါ');
  String get noSearchHint => _t(
    'Try a different code or package name.',
    'အခြားကုဒ် သို့မဟုတ် ပက်ကေ့ချ်အမည်ဖြင့် ရှာပါ။',
  );
  String voucherCount(int n) => _t('$n vouchers', 'ဗောက်ချာ $n ခု');
  String mixedPackages(int n) => _t('$n packages', 'ပက်ကေ့ချ် $n မျိုး');
  String get loadFromCloud => _t('Load from cloud', 'Cloud မှ ဖတ်ယူမယ်');
  String get loadingCloud =>
      _t('Loading vouchers…', 'ဗောက်ချာများ ဖတ်ယူနေသည်…');
  String cloudLoaded(int n) => _t(
    'Loaded $n vouchers from cloud',
    'Cloud မှ ဗောက်ချာ $n ခု ဖတ်ပြီးပါပြီ',
  );
  String get statusUnused => _t('Unused', 'မသုံးရသေး');
  String get statusInUse => _t('In use', 'အသုံးပြုနေသည်');
  String get statusExpired => _t('Expired', 'သက်တမ်းကုန်');
  String get statusUnknown => _t('Unknown', 'မသိရသေး');
  String get voucherDetails => _t('Voucher details', 'ဗောက်ချာ အသေးစိတ်');
  String get copyCode => _t('Copy code', 'ကုဒ်ကူးယူ');
  String get validityLabel => _t('Validity', 'သက်တမ်း');
  String get price => _t('Price', 'စျေးနှုန်း');
  String get devices => _t('Devices', 'စက်အရေအတွက်');
  String get speed => _t('Speed', 'အမြန်နှုန်း');
  String get codeLabel => _t('Code', 'ကုဒ်');
  String get packageLabel => _t('Package', 'ပက်ကေ့ချ်');
  String get quotaLabel => _t('Quota', 'ခွင့်ပြုပမာဏ');
  String get commentLabel => _t('Comment (optional)', 'မှတ်ချက် (မလိုအပ်)');
  String get createdAt => _t('Created', 'ဖန်တီးချိန်');
  String get expiresAt => _t('Expires', 'သက်တမ်းကုန်ချိန်');
  String get usedTimeLabel => _t('Used duration', 'အသုံးပြုချိန်');

  /// Localized validity label for a voucher / package (minutes).
  String validity(int minutes) {
    if (minutes <= 0) return _t('Unlimited', 'အကန့်အသတ်မရှိ');
    if (minutes % 1440 == 0) {
      final d = minutes ~/ 1440;
      return isMy ? '$d ရက်' : '$d ${d == 1 ? 'Day' : 'Days'}';
    }
    if (minutes % 60 == 0) {
      final h = minutes ~/ 60;
      return isMy ? '$h နာရီ' : '$h ${h == 1 ? 'Hour' : 'Hours'}';
    }
    return isMy ? '$minutes မိနစ်' : '$minutes Min';
  }

  // Export / print
  String get printExport => _t('Print / Export PDF', 'ပရင့်ထုတ် / PDF ထုတ်ယူ');
  String get exportTitle =>
      _t('Print A4 vouchers', 'A4 ဗောက်ချာများ ပရင့်ထုတ်ရန်');
  String exportSubtitle(int n) => _t(
    '$n vouchers will be laid out 8 per A4 page.',
    'ဗောက်ချာ $n ခုကို A4 စာမျက်နှာတစ်ခုလျှင် ၈ ခုနှုန်းဖြင့် ပရင့်ထုတ်ပါမည်။',
  );
  String get pdfHeaderLabel => _t('Header title', 'ခေါင်းစဉ်');
  String get pdfFooterLabel => _t('Footer note', 'အောက်ခြေစာသား');
  String get pdfHeaderDefaultText => 'WiFi Voucher';
  String get pdfFooterDefaultText => 'Thank you for using our WiFi!';
  String get pdfNote => _t(
    'Vouchers are laid out 8 per A4 page in a 2 × 4 grid. PDF labels are in English because the built-in PDF font does not support Myanmar script.',
    'ဗောက်ချာများကို A4 စာမျက်နှာတစ်ခုလျှင် ၂ × ၄ စီဖြင့် ၈ ခု ဖော်ပြပါမည်။ Built-in PDF font သည် မြန်မာစာလုံးများကို မပံ့ပိုးသောကြောင့် PDF စာသားများကို အင်္ဂလိပ်ဘာသာဖြင့်သာ ဖော်ပြပါသည်။',
  );
  String get showPriceOnPdf =>
      _t('Show price on vouchers', 'ဗောက်ချာများပေါ်တွင် စျေးနှုန်းပြရန်');
  String get printAction => _t('Print / Save PDF', 'ပရင့်ထုတ် / PDF သိမ်း');
  String get shareAction => _t('Share PDF', 'PDF မျှဝေ');
  String get exporting => _t('Preparing PDF…', 'PDF ပြင်ဆင်နေသည်…');
  String get exportFailed =>
      _t('Could not create the PDF.', 'PDF ဖန်တီး၍ မရပါ။');
  String get shareFailed => _t('Could not share the PDF.', 'PDF မျှဝေ၍ မရပါ။');
  String get exportNoVouchers =>
      _t('There are no vouchers to print.', 'ပရင့်ထုတ်ရန် ဗောက်ချာ မရှိပါ။');

  // Generator
  String get generateTitle => _t('Generate vouchers', 'ဗောက်ချာ ထုတ်ယူရန်');
  String get generateSubtitle => _t(
    'Create a batch from a Ruijie package',
    'Ruijie Package တစ်ခုမှ ဗောက်ချာအသုတ်ကို ဖန်တီးပါ',
  );
  String get packageHint => _t('Choose a package', 'ပက်ကေ့ချ်တစ်ခု ရွေးပါ');
  String get packagesLoading =>
      _t('Loading packages…', 'ပက်ကေ့ချ်များ ဖတ်ယူနေသည်…');
  String get noPackagesTitle =>
      _t('No voucher packages', 'ဗောက်ချာ ပက်ကေ့ချ် မတွေ့ပါ');
  String get noPackagesHint => _t(
    'Create a voucher package in Ruijie Cloud for this site first, then refresh.',
    'ဤဆိုဒ်အတွက် Ruijie Cloud တွင် ဗောက်ချာ Package အရင်ဖန်တီးပြီးမှ ပြန်လည်ဖတ်ယူပါ။',
  );
  String get quantityLabel => _t('Quantity', 'အရေအတွက်');
  String get quantityHint => '1 – 2000';
  String get codeFormatLabel => _t('Code format', 'ကုဒ်ပုံစံ');
  String get formatNumeric => _t('Numbers only', 'ဂဏန်းသီးသန့်');
  String get formatAlnum => _t('Letters + numbers', 'စာလုံးရော ဂဏန်းရော');
  String get formatAlpha => _t('Letters only', 'စာလုံးသီးသန့်');
  String get codeLengthLabel => _t('Code length', 'ကုဒ်အရှည်');
  String chars(int n) => _t('$n characters', 'အက္ခရာ $n လုံး');
  String get commentHint =>
      _t('e.g. Event name or batch note', 'ဥပမာ ပွဲအမည် သို့မဟုတ် မှတ်ချက်');
  String get generateButton => _t('Generate vouchers', 'ဗောက်ချာ ထုတ်မယ်');
  String get generatingButton => _t('Generating…', 'ထုတ်ယူနေသည်…');
  String batchProgress(int cur, int total) =>
      _t('Generating batch $cur of $total…', 'အသုတ် $cur/$total ထုတ်ယူနေသည်…');
  String progressGenerated(int done, int total) =>
      _t('$done of $total generated…', '$total ခုအနက် $done ခု ထုတ်ပြီးပါပြီ…');
  String get invalidQuantity => _t(
    'Quantity must be between 1 and 2000.',
    'အရေအတွက်သည် ၁ မှ ၂၀၀၀ အတွင်း ဖြစ်ရပါမည်။',
  );
  String get packageRequired =>
      _t('Please select a package.', 'ပက်ကေ့ချ်တစ်ခု ရွေးပါ။');
  String get packageNotReady => _t(
    'This package has no voucher profile. Pick another package.',
    'ဤပက်ကေ့ချ်တွင် voucher profile မရှိပါ။ အခြားပက်ကေ့ချ်ကို ရွေးပါ။',
  );
  String generatedSuccess(int n) =>
      _t('Generated $n vouchers', 'ဗောက်ချာ $n ခု ထုတ်ယူပြီးပါပြီ');
  String partialGenerated(int n) => _t(
    'Created $n vouchers before an error occurred.',
    'အမှားမတိုင်မီ ဗောက်ချာ $n ခု ထုတ်ယူပြီးပါပြီ။',
  );
  String get maxPerCallNote => _t(
    'Up to 500 vouchers per API call — larger orders are split automatically.',
    'API တစ်ကြိမ်လျှင် ၅၀၀ အထိ ထုတ်နိုင်ပြီး ပိုများပါက အလိုအလျောက် ခွဲထုတ်ပါမည်။',
  );
  String get viewGenerated =>
      _t('View generated vouchers', 'ထုတ်ထားသော ဗောက်ချာများ ကြည့်ရန်');
  String get packageMeta => _t('Package details', 'ပက်ကေ့ချ် အသေးစိတ်');

  // Online users
  String get usersTitle => _t('Online users', 'အွန်လိုင်း အသုံးပြုသူများ');
  String get usersSubtitle => _t(
    'Connected clients and bypass check',
    'ချိတ်ဆက်ထားသော စက်များနှင့် ဘိုင်ပက်စ် စစ်ဆေးမှု',
  );
  String onlineSummary(int n) => _t('$n online', 'အွန်လိုင်း $n');
  String bypassSummary(int n) => _t('$n bypass risk', 'ဘိုင်ပက်စ် အန္တရာယ် $n');
  String thresholdChip(int mb) => _t('Alert ≥ $mb MB', 'သတိပေးပမာဏ $mb MB');
  String get autoRefreshOn =>
      _t('Auto refresh 30s', 'အလိုအလျောက် ပြန်ဖတ်မယ် (၃၀ စက္ကန့်)');
  String get bypassInfoBody => _t(
    'A client is flagged when Ruijie Cloud reports no authenticated identity and its data usage reaches the threshold.',
    'Ruijie Cloud မှ အတည်ပြုထားသော အသုံးပြုသူအထောက်အထား မရှိဟု ပြသပြီး ဒေတာအသုံးပြုမှုသည် သတ်မှတ်ပမာဏသို့ ရောက်ပါက အန္တရာယ်အဖြစ် သတိပေးပါမည်။',
  );
  String get noUsersTitle =>
      _t('No online users', 'အွန်လိုင်း အသုံးပြုသူ မရှိပါ');
  String get noUsersHint => _t(
    'Tap refresh to check again.',
    'ပြန်လည်စစ်ဆေးရန် Refresh ကို နှိပ်ပါ။',
  );
  String get dataUsage => _t('Data usage', 'ဒေတာ အသုံးပြုမှု');
  String get onlineFor => _t('Online for', 'အွန်လိုင်းပေါ်နေသည့် ကြာချိန်');
  String get noLogin => _t('No login', 'လော့ဂ်အင် မဝင်ထား');
  String get authenticated => _t('Authenticated', 'အတည်ပြုပြီး');
  String get bypassBadge => _t('Bypass risk', 'ဘိုင်ပက်စ် အန္တရာယ်');
  String get blockButton => _t('Block', 'ပိတ်ဆို့');
  String get unblockButton => _t('Unblock', 'ပြန်ဖွင့်');
  String get blockingLabel => _t('Blocking…', 'ပိတ်ဆို့နေသည်…');
  String get unblockingLabel => _t('Unblocking…', 'ပြန်ဖွင့်နေသည်…');
  String get blockedBadge => _t('Blocked', 'ပိတ်ဆို့ထားသည်');
  String get blockConfirmTitle =>
      _t('Block this device?', 'ဤစက်ကို ပိတ်ဆို့မလား?');
  String blockConfirmBody(String mac) => _t(
    '$mac will be added to the Ruijie Cloud MAC deny list and disconnected from WiFi.',
    '$mac ကို Ruijie Cloud MAC deny list ထဲသို့ ထည့်ပြီး WiFi မှ ဖြုတ်ပါမည်။',
  );
  String get unblockConfirmTitle =>
      _t('Unblock this device?', 'ဤစက်ကို ပြန်ဖွင့်မလား?');
  String unblockConfirmBody(String mac) => _t(
    '$mac will be removed from the MAC deny list.',
    '$mac ကို MAC deny list မှ ဖယ်ရှားပါမည်။',
  );
  String blockSuccess(String mac) =>
      _t('$mac blocked', '$mac ကို ပိတ်ဆို့ပြီးပါပြီ');
  String unblockSuccess(String mac) =>
      _t('$mac unblocked', '$mac ကို ပြန်ဖွင့်ပြီးပါပြီ');
  String get blockFailed =>
      _t('Could not block this device', 'ဤစက်ကို ပိတ်ဆို့၍ မရပါ');
  String get unblockFailed =>
      _t('Could not unblock this device', 'ဤစက်ကို ပြန်ဖွင့်၍ မရပါ');
  String get portalRequiredTitle => _t(
    'Ruijie account sign-in required',
    'Ruijie အကောင့် ဝင်ရောက်ရန် လိုအပ်သည်',
  );
  String get portalRequiredBody => _t(
    "Ruijie's public OpenAPI has no client-block endpoint. To block or unblock a device, sign in with your Ruijie Cloud account inside the app. The sign-in page is Ruijie's official page; only the session cookie is kept on this phone.",
    'Ruijie ၏ Public OpenAPI တွင် စက်ပိတ်ဆို့သည့် endpoint မပါဝင်ပါ။ စက်ကို ပိတ်ဆို့/ပြန်ဖွင့်ရန် App အတွင်း Ruijie Cloud အကောင့်ဖြင့် ဝင်ရောက်ပါ။ ဝင်ရောက်သည့်စာမျက်နှာသည် Ruijie ၏ တရားဝင်စာမျက်နှာဖြစ်ပြီး session cookie ကိုသာ ဤဖုန်းတွင် သိမ်းဆည်းထားပါသည်။',
  );
  String get signInRuijie => _t('Sign in to Ruijie', 'Ruijie သို့ ဝင်ရောက်ရန်');
  String get copyMac => _t('Copy MAC', 'MAC ကူးယူ');
  String blockedDevicesTitle(int n) =>
      _t('Blocked devices ($n)', 'ပိတ်ဆို့ထားသော စက်များ ($n)');
  String updatedAt(String time) =>
      _t('Updated $time', 'နောက်ဆုံးဖတ်ချိန် $time');
  String get ipLabel => _t('IP address', 'IP လိပ်စာ');
  String get macLabel => _t('MAC address', 'MAC လိပ်စာ');
  String get signalLabel => _t('Signal', 'အချက်ပြစနစ်');
  String get connectionLabel => _t('Connection', 'ချိတ်ဆက်မှု');
  String get identityLabel => _t('Identity', 'အထောက်အထား');

  // Settings
  String get settingsTitle => _t('Settings', 'ဆက်တင်');
  String get settingsSubtitle => _t(
    'Account, language and preferences',
    'အကောင့်၊ ဘာသာစကားနှင့် ရွေးချယ်စရာများ',
  );
  String get accountSection => _t('Account', 'အကောင့်');
  String get connectionSection => _t('Connection', 'ချိတ်ဆက်မှု');
  String get portalSection => _t(
    'Portal session (Block / Unblock)',
    'Portal session (ပိတ်ဆို့ / ပြန်ဖွင့်ရန်)',
  );
  String get portalSectionNote => _t(
    "Blocking uses Ruijie Cloud's portal because the public OpenAPI has no block endpoint.",
    'Public OpenAPI တွင် Block endpoint မပါဝင်သောကြောင့် ပိတ်ဆို့ခြင်းကို Ruijie Cloud Portal မှတစ်ဆင့် ပြုလုပ်ပါသည်။',
  );
  String get portalConnected => _t('Connected', 'ချိတ်ဆက်ပြီး');
  String get portalDisconnected => _t('Not connected', 'မချိတ်ဆက်ရသေး');
  String get portalAutoNote => _t(
    'Email & Password mode signs in to the portal automatically.',
    'အီးမေးလ်နှင့် စကားဝှက် နည်းလမ်းဖြင့် portal သို့ အလိုအလျောက် ဝင်ရောက်ပါသည်။',
  );
  String get portal2faRequired => _t(
    'Two-factor authentication is enabled on this account. Sign in to the portal manually below.',
    'ဤအကောင့်တွင် နှစ်ဆင့်အတည်ပြုချက် ဖွင့်ထားပါသည်။ အောက်တွင် portal သို့ ကိုယ်တိုင်ဝင်ရောက်ပါ။',
  );
  String get portalCaptchaRequired => _t(
    'Ruijie Cloud asked for a verification code. Sign in to the portal manually below.',
    'Ruijie Cloud မှ အတည်ပြုကုဒ် တောင်းခံနေပါသည်။ အောက်တွင် portal သို့ ကိုယ်တိုင်ဝင်ရောက်ပါ။',
  );
  String get portalSignIn =>
      _t('Sign in to Ruijie Cloud', 'Ruijie Cloud သို့ ဝင်ရောက်ရန်');
  String get portalSignInSuccess =>
      _t('Ruijie portal signed in', 'Ruijie portal သို့ ဝင်ရောက်ပြီးပါပြီ');
  String get portalSignOut => _t('Sign out', 'ထွက်ရန်');
  String get portalSignOutConfirmTitle =>
      _t('Sign out of Ruijie portal?', 'Ruijie portal မှ ထွက်မလား?');
  String get portalSignOutConfirmBody => _t(
    'The saved portal session will be removed from this device. Block / Unblock will ask you to sign in again.',
    'သိမ်းထားသော portal session ကို ဤစက်မှ ဖယ်ရှားပါမည်။ Block / Unblock ပြုလုပ်ရန် ပြန်လည်ဝင်ရောက်ရန် တောင်းဆိုပါမည်။',
  );
  String get portalSignedOut =>
      _t('Portal session removed', 'Portal session ကို ဖယ်ရှားပြီးပါပြီ');
  String get portalExpired => _t(
    'Portal session expired. Please sign in again.',
    'Portal session သက်တမ်းကုန်သွားပါပြီ။ ပြန်လည်ဝင်ရောက်ပါ။',
  );
  String get portalLoginCancelled =>
      _t('Sign-in was cancelled.', 'ဝင်ရောက်မှုကို ပယ်ဖျက်လိုက်ပါသည်။');
  String get portalSignInFailed => _t(
    'Sign-in did not complete. Please try again.',
    'ဝင်ရောက်မှု မပြီးဆုံးပါ။ ထပ်စမ်းပါ။',
  );
  String get languageSection => _t('Language', 'ဘာသာစကား');
  String get languageLabel => _t('App language', 'App ဘာသာစကား');
  String get languageEnglish => 'English';
  String get languageMyanmar => 'မြန်မာ';
  String get preferencesSection => _t('Preferences', 'ရွေးချယ်စရာများ');
  String get thresholdLabel =>
      _t('Bypass alert threshold', 'ဘိုင်ပက်စ် သတိပေးပမာဏ');
  String thresholdValue(int mb) => '$mb MB';
  String get thresholdDialogTitle =>
      _t('Alert threshold (MB)', 'သတိပေးပမာဏ (MB)');
  String get thresholdDialogHint => _t('e.g. 500', 'ဥပမာ 500');
  String get thresholdSaved =>
      _t('Threshold updated', 'သတိပေးပမာဏ ပြောင်းလဲပြီးပါပြီ');
  String get thresholdInvalid => _t(
    'Enter a number between 1 and 102400 MB.',
    '၁ မှ ၁၀၂၄၀၀ MB အတွင်း ဂဏန်းထည့်ပါ။',
  );
  String get disconnect => _t('Disconnect', 'ချိတ်ဆက်မှု ဖြတ်မယ်');
  String get disconnectConfirmTitle => _t(
    'Disconnect from Ruijie Cloud?',
    'Ruijie Cloud မှ ချိတ်ဆက်မှု ဖြတ်မလား?',
  );
  String get disconnectConfirmBody => _t(
    'Saved email, password, App ID, Secret / token and portal session will be removed from this device.',
    'သိမ်းထားသော အီးမေးလ်၊ စကားဝှက်၊ App ID၊ Secret / token နှင့် portal session များကို ဤစက်မှ ဖယ်ရှားပါမည်။',
  );
  String get accountNameLabel => _t('Signed in as', 'ဝင်ရောက်ထားသူ');
  String get modeLabel => _t('Sign-in method', 'ဝင်ရောက်မှုနည်းလမ်း');
  String get serverLabel => _t('Cloud server', 'Cloud ဆာဗာ');
  String get siteLabel => _t('Current site', 'လက်ရှိဆိုဒ်');
  String get aboutSection => _t('About', 'အကြောင်း');
  String get aboutBody => _t(
    'KG Master Voucher Manager v1.0.0\nConnects directly to Ruijie Cloud OpenAPI. Voucher, account and online-user data comes from your Ruijie Cloud network. Credentials stay on this device.',
    'KG Master Voucher Manager v1.0.0\nRuijie Cloud OpenAPI နှင့် တိုက်ရိုက်ချိတ်ဆက်ပါသည်။ ဗောက်ချာ၊ အကောင့်နှင့် အွန်လိုင်းအသုံးပြုသူ အချက်အလက်များသည် သင့် Ruijie Cloud ကွန်ရက်မှ ရယူထားခြင်းဖြစ်ပါသည်။ အထောက်အထားများကို ဤစက်ပေါ်တွင်သာ သိမ်းဆည်းထားပါသည်။',
  );
  String get versionLabel => _t('Version', 'ဗားရှင်း');

  // Errors
  String get sessionExpired => _t(
    'Session expired. Reconnect from Settings.',
    'Session သက်တမ်းကုန်သွားပါပြီ။ ဆက်တင်မှ ပြန်လည်ချိတ်ဆက်ပါ။',
  );
  String get reconnect => _t('Reconnect', 'ပြန်လည်ချိတ်ဆက်မယ်');
  String get networkError => _t(
    'Cannot reach Ruijie Cloud. Check your internet connection and try again.',
    'Ruijie Cloud ကို မချိတ်ဆက်နိုင်ပါ။ အင်တာနက်ချိတ်ဆက်မှုကို စစ်ဆေးပြီး ထပ်စမ်းပါ။',
  );
  String get apiErrAppId => _t(
    'Invalid App ID or App Secret.',
    'App ID သို့မဟုတ် App Secret မှားနေပါသည်။',
  );
  String get apiErrLogin => _t(
    'Login failed. Check your App ID and App Secret.',
    'ဝင်ရောက်မှု မအောင်မြင်ပါ။ App ID နှင့် App Secret ကို စစ်ဆေးပါ။',
  );
  String get apiErrEmailLogin => _t(
    'Incorrect email or password.',
    'အီးမေးလ် သို့မဟုတ် စကားဝှက် မှားနေပါသည်။',
  );
  String get apiErrParam => _t(
    'Invalid request parameters.',
    'တောင်းဆိုမှု ပါရာမီတာများ မှားနေပါသည်။',
  );
  String get apiErrToken => _t(
    'Access token is invalid or expired.',
    'Access Token မှားနေသည် သို့မဟုတ် သက်တမ်းကုန်သွားပါပြီ။',
  );
  String get apiErrPermission => _t(
    'This app has no permission for that action.',
    'ဤလုပ်ဆောင်ချက်အတွက် ခွင့်ပြုချက် မရှိပါ။',
  );
  String get apiErrTimeout => _t(
    'Ruijie Cloud timed out. Please try again.',
    'Ruijie Cloud မှ ပြန်မလာပါ။ ထပ်စမ်းပါ။',
  );
  String get apiErrRunning => _t(
    'Ruijie Cloud is still processing. Try again shortly.',
    'Ruijie Cloud မှ ဆောင်ရွက်နေဆဲဖြစ်သည်။ ခဏနေမှ ထပ်စမ်းပါ။',
  );
  String get apiErrInternal => _t(
    'Ruijie Cloud internal error. Try again later.',
    'Ruijie Cloud အတွင်းပိုင်း အမှားဖြစ်ပေါ်နေပါသည်။ နောက်မှ ထပ်စမ်းပါ။',
  );
  String get unknownError => _t(
    'Something went wrong. Please try again.',
    'တစ်ခုခု မှားယွင်းသွားပါသည်။ ထပ်စမ်းပါ။',
  );

  String apiError(int code, String message) {
    switch (code) {
      case 1:
        return apiErrAppId;
      case 2:
        return apiErrParam;
      case 3:
      case 4:
      case 401:
      case 403:
        return apiErrToken;
      case 5:
        return apiErrPermission;
      case 7:
        return apiErrTimeout;
      case 25:
        return apiErrRunning;
      case 1009:
        return apiErrLogin;
      case 1106:
      case 17:
        return apiErrEmailLogin;
      case -1002:
        return apiErrInternal;
      default:
        if (message.trim().isNotEmpty) return message.trim();
        return isMy ? 'အမှား ($code)' : 'Error ($code)';
    }
  }

  /// Localized description for a raw error message persisted in AppState
  /// (`packagesError`, `cloudError`, `usersError`).
  String describeErrorText(String message) {
    final raw = message.trim();
    if (raw.isEmpty) return unknownError;
    final m = raw.toLowerCase();
    if (m.contains('timed out') || m.contains('timeout')) return apiErrTimeout;
    if (m.contains('two-factor') || m.contains('2fa')) {
      return portal2faRequired;
    }
    if (m.contains('verification code') || m.contains('captcha')) {
      return portalCaptchaRequired;
    }
    if (m.contains('incorrect username or password') ||
        m.contains('incorrect email') ||
        m.contains('email or password')) {
      return apiErrEmailLogin;
    }
    if (m.contains('portal session') || m.contains('portal expired')) {
      return portalExpired;
    }
    if (m.contains('network') ||
        m.contains('failed host lookup') ||
        m.contains('socket') ||
        m.contains('connection') ||
        m.contains('unreachable')) {
      return networkError;
    }
    if (m.contains('app id') ||
        m.contains('appid') ||
        m.contains('app secret')) {
      return apiErrAppId;
    }
    if (m.contains('access token') || m.contains('token')) return apiErrToken;
    if (m.contains('permission') || m.contains('unauthorized')) {
      return apiErrPermission;
    }
    if (m.contains('processing') ||
        m.contains('still running') ||
        m.contains('already running')) {
      return apiErrRunning;
    }
    if (m.contains('internal error') || m.contains('internal')) {
      return apiErrInternal;
    }
    if (m.contains('quantity')) return invalidQuantity;
    if (m.contains('profile') || m.contains('package')) return packageNotReady;
    if (m.contains('no site')) return noSites;
    return raw;
  }

  /// Localized description for any exception thrown by the API / portal.
  String describeError(Object? error) {
    if (error == null) return unknownError;
    if (error is NetworkException) return networkError;
    if (error is RuijieException) {
      if (error.code == -1 && error.message.isNotEmpty) return error.message;
      final lower = error.message.toLowerCase();
      if ((error.code == 3 || error.code == 4) &&
          (lower.contains('portal') ||
              lower.contains('session expired') ||
              lower.contains('sign in'))) {
        return portalExpired;
      }
      return apiError(error.code, error.message);
    }
    if (error is PortalCancelledException) return portalLoginCancelled;
    if (error is PortalRequiredException) return portalRequiredBody;
    if (error is PortalExpiredException) return portalExpired;
    if (error is PortalException) {
      final raw = error.message.trim();
      final lower = raw.toLowerCase();
      if (lower.contains('two-factor') || lower.contains('2fa')) {
        return portal2faRequired;
      }
      if (lower.contains('verification code') || lower.contains('captcha')) {
        return portalCaptchaRequired;
      }
      if (lower.contains('incorrect username or password') ||
          lower.contains('incorrect email') ||
          lower.contains('email or password')) {
        return apiErrEmailLogin;
      }
      return raw.isEmpty ? portalSignInFailed : raw;
    }
    final s = error.toString().replaceFirst('Exception: ', '').trim();
    return s.isEmpty ? unknownError : s;
  }
}
