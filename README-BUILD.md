# بناء FitEG خارج صندوق التطوير

الصندوق اللي بنشتغل عليه ٢ جيجا رام بس، والبناء بيسقّطه. البناء هنا بيتم على
GitHub Actions (٧ جيجا رام، مجاني للريبوهات العامة).

## الخطوات

1. اعمل ريبو جديد على GitHub (عام أو خاص).
2. من جهازك، جوّه مجلد المشروع:
   ```
   git init && git add -A && git commit -m "FitEG"
   git remote add origin https://github.com/<user>/<repo>.git
   git push -u origin main
   ```
3. الـworkflow بيشتغل لوحده مع أول push، أو من تبويب **Actions → Build FitEG APK → Run workflow**.
4. لما يخلص: **Actions → آخر تشغيل → Artifacts → fiteg-apk** فيه الـAPK و`apk.sha256`.

## لو حبيت تبني على جهاز عندك

```
flutter pub get
./build.sh          # نسخة release لـarm64
./build.sh --debug  # نسخة تجربة
```

## حاجات لازم تكون في الريبو

- `assets/seed/*` (بيانات التمارين والأكل والبرامج) — موجودة.
- `assets/media/edb/*` و`assets/art/*` — الصور. لو الريبو كبير، شيلهم وشغّل
  `python3 tools/tools_fetch_edb_media.py && python3 tools_assets.py` قبل البناء.
- `android/` و`pubspec.yaml`.

## علامة testOnly

`build.sh` والـworkflow الاتنين بيرفضوا يسلّموا APK فيه `android:testOnly`،
لأن أندرويد بيرفض تثبيته («الحزمة غير صالحة»).
