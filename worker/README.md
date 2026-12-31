# fiteg-photo Worker

The app posts a photo; the Worker asks Gemini for the dishes in it and returns
JSON. The Gemini key is a Worker secret (`GEMINI_API_KEY`), never in the APK.
Calories always come from the app's own food table.

Deploy:
    cd worker && npx wrangler deploy
    npx wrangler secret put GEMINI_API_KEY     # paste the key when prompted

Free plan: 100,000 requests/day. The app degrades to manual search on any
non-200 (offline, quota, unreadable photo).
