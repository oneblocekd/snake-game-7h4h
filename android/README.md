# Android / Google Play

This Android Studio project wraps the live game at
`https://oneblocekd.github.io/snake-game-7h4h/`. The web game stays hosted on
GitHub Pages, so new website releases appear in the app without republishing
the Android shell. Players need an internet connection.

## Build and test

1. Install Android Studio with JDK 17+ and Android SDK Platform 36.
2. Open this `android` folder in Android Studio and allow Gradle sync.
3. Run the `app` configuration on an Android device or emulator. Test game
   controls, score submission, party multiplayer, and offline/reconnect behavior.
4. In Android Studio, choose **Build > Generate Signed Bundle / APK** and
   create an Android App Bundle (`.aab`) with a new upload key. Keep the key and
   its passwords private and backed up; do not commit them to this repository.

The application ID is `com.oneblocekd.thesnakesofjee`. Google Play treats the
package name as permanent, so confirm it is available before creating the Play
Console listing.

## Before release

- Create a Google Play developer account and app listing.
- Add a real support email, privacy policy URL, screenshots, and a 512 × 512
  store icon in Play Console.
- Complete the Data safety, content rating, target audience, and app access
  declarations accurately. The game sends chosen nicknames/team names and
  scores to its Supabase leaderboard and uses Supabase Realtime for party play.
- Upload the signed `.aab` to an internal testing track first. New personal
  developer accounts may have a required closed-testing period before
  production access.
- Use Play App Signing and retain a secure backup of the upload key.

The app targets API 36, the current Google Play target requirement for standard
phone and tablet apps as of August 2026. Google Play review and account
requirements still apply; building the bundle does not guarantee approval.
