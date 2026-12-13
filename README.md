# Secret Santa (Phase 1)

A closed, Christmas-themed Secret Santa mobile app for our company.

## Repository Layout

- `Christmas-Wonderland-Api/` — NestJS (TypeScript) + Mongoose + MongoDB
- `Christmas-Wonderland-Flutter/` — Flutter (Dart, null-safe, Android-first, iOS/web-ready)
  - `three_scene/` — source of the animated three.js North Pole backdrop (bundled into `assets/three/`)
- `docker-compose.yml` — Backend + MongoDB 7 services

## 1. Google Cloud Console Setup (OAuth 2.0)

Create **three** OAuth 2.0 Client IDs in the same Google Cloud project:

1. **Web application client** (used by the backend to verify `idToken`, and passed as `serverClientId` in Flutter):
   - Copy the **Web Client ID** and **Web Client Secret** into `Christmas-Wonderland-Api/.env` (`GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`).
   - Pass the **Web Client ID** to Flutter via `--dart-define=GOOGLE_WEB_CLIENT_ID=<WEB_CLIENT_ID>`.
2. **Android client**:
   - Package name: your Android `applicationId` (e.g., `com.example.christmas_wonderland`).
   - SHA-1 signing certificate fingerprint:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
     (Also add your release keystore SHA-1 for production builds.)
3. **iOS client**:
   - Bundle ID: your iOS `PRODUCT_BUNDLE_IDENTIFIER`.

## 2. Backend Setup & Seed

```bash
cp Christmas-Wonderland-Api/.env.example Christmas-Wonderland-Api/.env
# Edit Christmas-Wonderland-Api/.env with your GOOGLE_CLIENT_ID, ALLOWED_EMAIL_DOMAIN, ADMIN_EMAILS, JWT_SECRET

docker compose up -d
```

Place the Excel file at `Christmas-Wonderland-Api/seed/Employee__Consult___Intern.xlsx` (sheet `Employees`, with an `Email` column for each of the 3 tables), then run:

```bash
cd Christmas-Wonderland-Api
npm run seed
```

Load the event content (event config, announcements, elf tips, onboarding quiz, trivia, daily missions, badges) from `seed/*.json`. It is idempotent: edit the JSON and re-run any time.

```bash
npm run seed:content
```

### Email notifications (optional)

Set the `SMTP_*` values in `Christmas-Wonderland-Api/.env` (see `.env.example`). For Gmail, use an [App Password](https://myaccount.google.com/apppasswords), not your normal password. Emails are sent for:

- **New North Pole Mail**: the recipient is told they got a letter (sender stays anonymous; at most one email per thread every 30 minutes).
- **Grand Reveal**: everyone is emailed once, when an admin opens it or when the reveal time passes.
- **Admin Console**: "Remind people to draw" (only those who haven't drawn) and "Email everyone" (custom announcement).

Without SMTP settings (or with `EMAIL_ENABLED=false`) emails are only logged. Set `APP_URL` to add an "Open Christmas Wonderland" button to emails. Gmail allows about 2,000 emails/day on Workspace accounts (500 on free accounts).

Load the participant list: copy `seed/participants.example.json` to `seed/participants.json`, fill in everyone (an empty `email` means they can be drawn but can't sign in), then run `npm run seed:participants`. The real list is gitignored because it contains personal data.

Run backend unit tests:

```bash
cd Christmas-Wonderland-Api
npm test
```

### Hosting on Google Cloud Run (Firebase project)

The API runs on Cloud Run in your Firebase/Google Cloud project; the database is MongoDB (e.g. MongoDB Atlas's free tier).

1. In the Firebase console create a project and upgrade it to the **Blaze** plan (Cloud Run needs billing; set a budget alert).
2. Create a free MongoDB Atlas cluster and database named `christmas_wonderland`; copy its connection string.
3. Put it in `deploy/cloudrun.env` as `MONGODB_URI=mongodb+srv://USER:PASSWORD@HOST/christmas_wonderland` (this file is gitignored and holds all production settings; `DATABASE_URL` is also supported).
4. Install the gcloud CLI, run `gcloud auth login`, then:

```bash
deploy/cloudrun-deploy.sh <your-project-id> --seed   # first time: creates indexes + loads data
deploy/cloudrun-deploy.sh <your-project-id>          # later updates
```

The script prints the API URL; build the app with `--dart-define=API_BASE_URL=<that URL>`. The service runs as a single instance (`--max-instances 1`) with CPU always on, so background email batches finish.

## 3. Flutter App

The project has no platform folders checked in yet. Generate them once:

```bash
cd Christmas-Wonderland-Flutter
flutter create --platforms=android,ios,web --project-name christmas_wonderland .
```

For Android **release** builds, add `<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml` (debug builds already have it).

### The 3D backdrop

A single three.js scene (snowy village, aurora, glowing tree, Santa's sleigh, fireworks) lives behind every screen. Each screen picks a camera "mode", and celebrations fire fireworks. It runs in a WebView on Android/iOS and in an iframe on web. On desktop, in tests, or if WebGL fails, a hand-painted Flutter backdrop is shown instead. It also downgrades itself on slow phones and pauses when the app is in the background.

The built bundle `assets/three/wonderland.js` is kept in the repo, so you only need Node to *change* the scene:

```bash
cd Christmas-Wonderland-Flutter/three_scene
npm install
npm run build      # or: npm run watch
# Preview without Flutter: serve ../assets/three and open index.html?mode=village
# (modes: login, village, deck, calm, mail, games, celebrate, reveal; add &burst=1 for fireworks)
```

Fonts (Mountains of Christmas, Quicksand) are bundled under `assets/fonts/` with their licences.

The app talks to the deployed API at `https://personal-project-sigma-lyart.vercel.app` by default, so `API_BASE_URL` is optional. To use a local backend instead, pass it explicitly. On the Android emulator `10.0.2.2` maps to your PC's `localhost`:

```bash
cd Christmas-Wonderland-Flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000 --dart-define=GOOGLE_WEB_CLIENT_ID=your-web-client-id.apps.googleusercontent.com
```

Run Flutter tests:

```bash
cd Christmas-Wonderland-Flutter
flutter test
```

Build a release APK:

```bash
cd Christmas-Wonderland-Flutter
flutter build apk --release --dart-define=GOOGLE_WEB_CLIENT_ID=your-web-client-id.apps.googleusercontent.com
```

## 4. Features

- **Village** — countdown, draw CTA, quick actions, workshop progress, anonymous live activity feed, announcements, elf tips.
- **Ornament deck** — anonymous mystery-gift cards; hold the ribbon to make the final pick; gift-unwrapping celebration.
- **My Child** — Dream Gifts, clues from their quiz, gift tracker (Not Started → Delivered).
- **North Pole Mail** — anonymous two-way threads with reactions.
- **Missions, Advent Calendar, Trivia, Guess your Santa** — earn points (each reward is claimable once, even with parallel taps).
- **Hall of Fame** — leaderboard, podium, badges and your next badge.
- **Grand Reveal** — locked countdown, then unwrap who your Santa was.
- **Secret Santa tasks** — on My Child, a Santa can set their child small tasks (10 points each, at most 5 unfinished at a time). The child sees them on the Missions tab as "From your Secret Santa", without the Santa's name.
- **Activities (admin)** — add, edit and switch off daily missions, Village announcements and trivia questions from the Admin Console; nothing is deleted, so points already earned stay. Note: `npm run seed:content` updates rows whose title matches its JSON files, so re-running it resets edits made in the app to those seeded items.
- **Tasks** — admins assign tasks to everyone, a group (Employees / Interns / Consultants) or chosen people, with points and an optional due date. Assignees see them at the top of the Missions tab, get an email, and earn the points once when they mark it done. Admins see who has and hasn't finished, and can withdraw a task.
- **Admin Console** — only for people whose role is `admin` (set via `ADMIN_EMAILS`); hidden from everyone else and every `/admin` endpoint refuses non-admins. Stats, manual reveal switch (audited), pick mappings, tasks, and email reminders/broadcasts. Admins also keep every employee feature.

## 5. Manual Test Checklist

- [ ] Sign in with personal `@gmail.com` -> rejected with "Please sign in with your office email".
- [ ] Sign in with unlisted company email -> rejected with 403 friendly message.
- [ ] Sign in with listed company email -> lands on the Village with the countdown and the 3D backdrop.
- [ ] Tap "Draw my Secret Santa child" -> swipe left skips card to back of stack.
- [ ] Swipe right or tap "Choose" -> hold-the-ribbon dialog ("This is final. You cannot change it.").
- [ ] Confirm pick -> confetti celebration screen with chosen person's name; swipe screen cannot be reopened.
- [ ] Relaunch app -> Village shows your picked child; the My Child tab shows their Dream Gifts.
- [ ] Open today's Advent door twice -> points awarded once.
- [ ] Admin: flip the reveal switch -> everyone's Grand Reveal unlocks.
- [ ] Logout -> returns to Login screen and clears secure storage.
