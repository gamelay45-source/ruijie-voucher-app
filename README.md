# Space RJ Voucher Manager

**Ruijie Cloud OpenAPI client for Android — vouchers, A4 PDF printing, and online-user monitoring.**
**Ruijie Cloud OpenAPI ကို အသုံးပြုသည့် Android ဗောက်ချာ စီမံခန့်ခွဲမှု App ဖြစ်သည်။**

Bilingual UI: **English / မြန်မာ** · Material 3 · Flutter

---

## မြန်မာဘာသာ

### လုပ်ဆောင်နိုင်သော အချက်များ

- **Ruijie Cloud ချိတ်ဆက်ခြင်း** — App ID + App Secret သို့မဟုတ် Access Token ဖြင့် ဝင်ရောက်နိုင်သည်။ App ID နှင့် Secret ဖြင့်ဝင်ပါက Access Token သက်တမ်းကုန်လျှင် အလိုအလျောက် ပြန်လည်ရယူပေးသည်။
- **ဆိုဒ် / Network ရွေးချယ်ခြင်း** — အကောင့်အောက်ရှိ group tree မှ ဆိုဒ်ကို ရွေးနိုင်ပြီး နောက်ဆုံးရွေးခဲ့သည့် ဆိုဒ်ကို မှတ်ထားသည်။
- **ဗောက်ချာ ထုတ်ယူခြင်း** — Package၊ အရေအတွက် (၁–၂၀၀၀)၊ ကုဒ်ပုံစံ (ဂဏန်းသီးသန့် / စာလုံးရော ဂဏန်းရော / စာလုံးသီးသန့်)၊ ကုဒ်အရှည် (၆–၉) နှင့် မှတ်ချက် ထည့်နိုင်သည်။ ၅၀၀ ထက်ပိုလျှင် API ခေါ်ဆိုမှုကို အလိုအလျောက် ခွဲထုတ်ပြီး ထုတ်ယူနေစဉ် တိုးတက်မှုကို ပြသသည်။
- **A4 PDF ပရင့်ထုတ်ခြင်း / မျှဝေခြင်း** — `pdf` + `printing` ဖြင့် A4 စာမျက်နှာတစ်ခုလျှင် ဗောက်ချာ ၈ ခု (၂ × ၄) စီ ဖော်ပြသည်။ Android Print မှတစ်ဆင့် PDF အဖြစ် သိမ်းနိုင်သည် သို့မဟုတ် Share လုပ်နိုင်သည်။
- **အွန်လိုင်း အသုံးပြုသူများ** — MAC၊ IP၊ ဒေတာအသုံးပြုမှု၊ အွန်လိုင်းပေါ်နေသည့်ကြာချိန်၊ အထောက်အထားနှင့် ချိတ်ဆက်မှုအချက်အလက်များကို ကြည့်နိုင်သည်။ ၃၀ စက္ကန့်တစ်ကြိမ် အလိုအလျောက် ပြန်လည်ဖတ်ယူနိုင်သည်။
- **Bypass risk သတိပေးချက်** — Ruijie Cloud မှ authenticated identity မရှိဟု ပြသပြီး ဒေတာအသုံးပြုမှုသည် သတ်မှတ်ပမာဏ (မူလ ၅၀၀ MB) နှင့် အထက်ရောက်ပါက အန္တရာယ်အဖြစ် အရောင်ဖြင့် သတိပေးသည်။ ပမာဏကို Settings တွင် ပြောင်းနိုင်သည်။
- **Block / Unblock** — စက်တစ်ခုကို ပိတ်ဆို့ခြင်း / ပြန်ဖွင့်ခြင်း။ Ruijie ၏ Public OpenAPI တွင် ဤလုပ်ဆောင်ချက်အတွက် endpoint မပါဝင်သောကြောင့် App အတွင်းရှိ Ruijie Cloud တရားဝင် Sign in စာမျက်နှာတွင် အကောင့်ဝင်ပြီးမှ ဆောင်ရွက်ပါသည်။
- **နှစ်ဘာသာ UI** — English နှင့် မြန်မာ ဘာသာစကားကို Login သို့မဟုတ် Settings မှ ပြောင်းနိုင်သည်။

### GitHub မှ APK ရယူခြင်း (Flutter မလိုပါ)

ဤ repo ကို GitHub သို့ push လုပ်ရုံဖြင့် `.github/workflows/build_apk.yml` က APK ကို အလိုအလျောက် build လုပ်ပေးပါမည်။

1. GitHub တွင် repo အသစ်တစ်ခု ဖန်တီးပါ။
2. ဤ folder ထဲမှ `git push` လုပ်ပါ (အောက်တွင် command များ ပေးထားသည်)။
3. GitHub repo ၏ **Actions** tab တွင် **Build Android APK** workflow အလုပ်လုပ်နေသည်ကို ကြည့်ပါ။
4. Build ပြီးဆုံးပါက APK ကို နေရာနှစ်ခုတွင် ရနိုင်သည် —
   - **Releases** — tag `v1.0.<run_number>` ဖြင့် `SpaceRJ-VoucherManager-v1.0.0-build<run_number>.apk` နှင့် `SpaceRJ-VoucherManager.apk` ကို ထုတ်ပေးထားမည်။ ဖုန်းမှ တိုက်ရိုက် Download လုပ်နိုင်သည်။
   - **Actions → workflow run → Artifacts** — `space-rj-voucher-manager-apk` (၃၀ ရက် သိမ်းထားသည်)။
5. GitHub မှ APK ကို ဖုန်းတွင် Install လုပ်ရန် Browser / File Manager အတွက် **Install unknown apps** ခွင့်ပြုချက် ပေးပါ။

> **မှတ်ချက် — GitHub Release အဆင့် မအောင်မြင်ပါက:** Repo ၏ **Settings → Actions → General → Workflow permissions** တွင် **Read and write permissions** ကို ရွေးထားပါ။ Workflow ဖိုင်တွင် `permissions: contents: write` ပေးထားသော်လည်း org/repo policy က ပိတ်ထားနိုင်သည်။
>
> Workflow ကို **Actions → Build Android APK → Run workflow** မှလည်း ကိုယ်တိုင် run နိုင်သည်။

### ကိုယ်တိုင် Build လုပ်လိုပါက

Flutter SDK (stable) နှင့် JDK 17 လိုအပ်သည်။

```bash
flutter pub get
flutter test
flutter build apk --release
```

APK သည် `build/app/outputs/flutter-apk/app-release.apk` တွင် ရှိမည်။

Release signing key အသုံးပြုလိုပါက `android/key.properties` ဖိုင်ဖန်တီးပြီး အောက်ပါအတိုင်း ထည့်ပါ (ဤဖိုင်ကို `.gitignore` က ကာကွယ်ထားသည်) —

```properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=/absolute/path/to/your-keystore.jks
```

မထည့်ထားပါက workflow က debug key ဖြင့် sign လုပ်ထားသော release APK ကို ထုတ်ပေးမည် (စမ်းသပ်ရန် / တိုက်ရိုက်သုံးရန် ရသည်)။

### ကန့်သတ်ချက်များ

- Block / Unblock သည် Ruijie Cloud portal ၏ `webproxy` ကို အသုံးပြုသဖြင့် Ruijie အကောင့်ဖြင့် App အတွင်း တစ်ကြိမ် Sign in လုပ်ရန် လိုအပ်သည်။ Portal session သက်တမ်းကုန်ပါက App က ပြန်လည် Sign in လုပ်ရန် တောင်းဆိုမည်။
- Access Token သီးသန့်ဖြင့် ဝင်ရောက်ပါက token သက်တမ်းကုန်လျှင် အလိုအလျောက် အသစ်မရယူနိုင်ပါ။ App ID + App Secret ဖြင့် ဝင်ရောက်ပါက အလိုအလျောက် ရယူပေးသည်။
- PDF စာသားများကို အင်္ဂလိပ်ဘာသာဖြင့်သာ ဖော်ပြသည်။ အကြောင်းမှာ built-in PDF font သည် မြန်မာစာလုံးများကို မပံ့ပိုးသောကြောင့် ဖြစ်သည်။ UI နှင့် ဗောက်ချာကုဒ်များမှာ မြန်မာဘာသာဖြင့် အပြည့်အဝ အသုံးပြုနိုင်သည်။
- အကောင့် App ID / Secret / Token / Portal session များကို ဖုန်းပေါ်တွင်သာ (`SharedPreferences`) သိမ်းဆည်းထားသည်။ Settings မှ **Disconnect** လုပ်ပါက ဖုန်းမှ ဖယ်ရှားပေးမည်။
- APK ကို CI မှ build လုပ်ရန် ရည်ရွယ်ထားသည်။ ဤ repo ကို ပြင်ဆင်သည့် ပတ်ဝန်းကျင်တွင် Flutter SDK မရှိသဖြင့် ဒေသတွင်း APK build မလုပ်နိုင်ပါ။

---

## English

### Features

- **Ruijie Cloud sign-in** — App ID + App Secret (auto-refreshes the access token on expiry) or a pasted Access Token.
- **Site / network picker** — flattened group tree from your Ruijie account; remembers the last selected site.
- **Voucher generator** — choose package, quantity (1–2000), code format (numeric / alphanumeric / alphabetic), code length (6–9) and an optional comment. Orders above 500 are split into automatic 500-code API batches with live progress.
- **A4 PDF print / share** — `pdf` + `printing`, 8 vouchers per A4 page in a 2 × 4 grid. Uses Android's print dialog (also offers *Save as PDF*) or the system share sheet.
- **Online users** — MAC, IP, data usage, online duration, identity and connection details. Optional 30-second auto refresh.
- **Bypass-risk warnings** — a client with no authenticated identity and data usage at/above the threshold (default 500 MB, configurable in Settings) is highlighted and sorted first.
- **Block / Unblock** — device-level block and unblock from each client card; blocked MACs are remembered locally.
- **Bilingual UI** — switch between English and မြန်မာ on the login screen or in Settings. Material 3 design throughout.

### Get the APK from GitHub Actions (no Flutter needed on your phone)

Pushing this repo to GitHub makes `.github/workflows/build_apk.yml` build the APK automatically.

1. Create an empty repository on GitHub.
2. Push this folder (commands below).
3. Open the repository's **Actions** tab and watch **Build Android APK**.
4. When it finishes, the APK is available in two places:
   - **Releases** — tag `v1.0.<run_number>`, with `SpaceRJ-VoucherManager-v1.0.0-build<run_number>.apk` and `SpaceRJ-VoucherManager.apk`. Download directly on your phone.
   - **Actions → workflow run → Artifacts** — `space-rj-voucher-manager-apk` (kept for 30 days).
5. On Android, allow **Install unknown apps** for your browser / file manager, then open the downloaded APK to install.

> **If the GitHub Release step fails:** in the repo go to **Settings → Actions → General → Workflow permissions** and select **Read and write permissions**. The workflow requests `contents: write`, but an organization or repository policy may still block it.
>
> You can also trigger it manually with **Actions → Build Android APK → Run workflow**.

### Build locally (optional)

Requires Flutter SDK (stable) and JDK 17.

```bash
flutter pub get
flutter test
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

For a custom release key, create `android/key.properties` (git-ignored):

```properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=/absolute/path/to/your-keystore.jks
```

Without it, the workflow signs the release APK with the debug key so it is ready to install for testing / direct use.

### How it connects

Default server: `https://cloud-as.ruijienetworks.com` (editable on the login screen).

- App ID mode: `POST /service/api/oauth20/client/access_token` with `appid` / `secret`, then `access_token=` query param on OpenAPI calls.
- Account info: `GET /service/api/org/account/info`
- Sites: `GET /service/api/group/single/tree?depth=BUILDING`
- Packages: `GET /service/api/intl/usergroup/list/{groupId}?pageIndex=1&pageSize=100`
- Create vouchers: `POST /service/api/open/auth/voucher/create/{groupId}`
- Cloud vouchers: `GET /service/api/open/auth/voucher/getList/{groupId}`
- Online users: `GET /service/api/open/v1/dev/user/current-user` with a legacy `POST /logbizagent/logbiz/api/sta/sta_users` fallback.
- Block / Unblock: Ruijie's public OpenAPI has **no** client-block endpoint. The app opens Ruijie's official sign-in page inside an in-app WebView (`MainActivity.kt`), keeps only the resulting session cookies, and posts the same `webproxy` envelopes the Ruijie Cloud portal uses (`/enet/conf/group/{gid}/mac_filter`). If the portal session expires, the app asks you to sign in again.

### Project structure

```
lib/
  main.dart                 App bootstrap + splash screen
  api/ruijie_api.dart       Ruijie Cloud OpenAPI client (pure Dart)
  models/models.dart        Site, package, voucher, online-client models
  state/app_state.dart      ChangeNotifier state, batching, portal block/unblock
  l10n/app_strings.dart     English / Myanmar copy + typed error messages
  services/                 PDF builder, print/share bridge, portal bridge
  screens/                  Login, Home shell, Vouchers, Generator, Users, Settings
  theme/, widgets/, utils/  Material 3 theme, shared widgets, formatters
android/                    Kotlin project + native WebView / portal bridge
test/logic_test.dart        Pure-Dart unit tests (formatters, API, PDF, envelopes)
.github/workflows/          Automatic release APK build on push
```

### Limitations

- Block / Unblock requires signing in to your Ruijie Cloud account in the in-app portal WebView. The app prompts automatically and asks again if Ruijie expires the session.
- Token-only sign-in cannot refresh an expired token automatically; App ID + Secret mode can.
- PDF labels stay English because the built-in Helvetica PDF font does not support Myanmar script. The UI and voucher codes fully support Myanmar.
- Credentials and portal cookies are stored only on the device; **Disconnect** clears them.
- The APK is built by the GitHub Actions workflow. No local APK build was run in the authoring environment because it has no Flutter SDK.

---

### Push to GitHub

```bash
# from this folder, once a GitHub repo exists:
git branch -M main
git remote add origin https://github.com/<your-username>/<your-repo>.git
git push -u origin main
```

If you use a Personal Access Token to push, use it as the password when prompted (or configure a credential helper). The workflow starts on the first push.
