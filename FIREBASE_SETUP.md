# Firebase Setup Guide (Android)

> **Note:** iOS builds require a Mac with Xcode. On Linux, focus on Android.

---

## 1. Create Firebase Project
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Create a project" 
3. Name it "Goals With Friends"

## 2. Enable Authentication
1. Go to **Authentication** → **Sign-in method**
2. Click **Google** → Enable → Save

## 3. Create Firestore Database
1. Go to **Firestore Database** → **Create database**
2. Select "Start in test mode"
3. Choose your region

## 4. Configure Android
1. In Firebase Console → Project Settings → Add App → **Android**
2. Package name: `com.goalswithfriends.goals_with_friends`
3. Download `google-services.json`
4. Place it in `android/app/google-services.json`

## 5. Get SHA-1 Key (Required for Google Sign-In)
```bash
cd /home/octavianu/repos/goals_with_friends/android
./gradlew signingReport 2>&1 | grep -A1 "SHA1"
```
Copy the SHA1 fingerprint and add it to your Firebase Android App settings.

## 6. Run the App
```bash
flutter run
```

---

## iOS (Requires Mac)
Skip iOS for now. When you have access to a Mac, you can configure it later.
