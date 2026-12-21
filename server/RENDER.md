# FinFloussi API on Render

This standalone Node.js 24 API uses SQLite and has no external npm dependencies. The included Blueprint provisions **one paid Starter web service and a 1 GB persistent disk**. Review the price before deploying. A free service's local files are temporary. Do not use temporary storage for real accounts.

## Deploy

1. Extract `FinFloussi-Render.zip`. Push the **contents** to a new GitHub repository so `render.yaml`, `package.json` and `api.mjs` sit at its root. Keep the repository private if you prefer.
2. In the [Render dashboard](https://dashboard.render.com/), select **New → Blueprint** and connect that repository. Review the plan, disk and service name, then deploy. The build runs `npm test` and the service runs `node api.mjs`.
3. Copy the actual HTTPS URL from Render. Open `/health` on that URL and check for `{"ok":true}`. The root path identifies the API.
4. Optional AI features require an OpenAI API key. Set `OPENAI_API_KEY` only in the web service's Environment settings. Never put it in Git or the APK. Accounts and sync work without it.

If creating a Web Service manually, use the same build and start commands, health path `/health`, and Node.js 24. Attach a persistent disk at `/var/data` and set `CLOUD_DB=/var/data/finfloussi.sqlite`. Render supplies `PORT` and `RENDER`. Keep a single instance. The API binds to `0.0.0.0` on Render.

## Connect Android

In the original Flutter project root, replace YOUR-SERVICE with the actual Render hostname prefix. Keep the trailing `/coach` and omit the Wi-Fi configuration file.

```powershell
flutter build apk --debug --no-pub --dart-define=COACH_URL=https://YOUR-SERVICE.onrender.com/coach
adb -d install -r build/app/outputs/flutter-apk/app-debug.apk
```

After installation the app uses HTTPS over the internet. It no longer needs a USB connection or a running PC. The current local APK still targets the PC until updated.

## Accounts and data

The deployment starts empty. The ZIP excludes the PC database. A new account with the same email has a different identity. Back up unsynced data before switching servers. Choose **Log out → Keep** on the old profile if switching accounts. To retain existing server identities, plan a private migration of the SQLite database before accepting registrations. Never commit it.

The service allows free registration. Premium is managed by the server operator. To enable it for a registered account, use the Render service shell and replace the example address.

```sh
node cloud.mjs enable user@example.org
```

Demo payments are disabled. Restarting the server clears sign-in tokens. Accounts and synced data remain on the mounted disk. Keep private backups. This setup is for a small deployment. Before public promotion, review registration limits, access controls and backup recovery.

[Blueprint reference](https://render.com/docs/blueprint-spec) · [Persistent disks](https://render.com/docs/disks) · [Node version](https://render.com/docs/node-version)
