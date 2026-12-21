# FinFloussi API

Run this folder independently with Node.js 24. No Flutter SDK or npm install is required.

- On Windows, double-click **start.cmd** to run the API and Android USB helper as separate background Node.js processes. You can close the terminal. Run it again after a PC restart.
- From this folder, use `npm run background` for the Windows background API alone, `npm run status` to check it, and `npm stop` to stop the background processes. Logs are in `api.log`, `api.error.log`, `usb.log` and `usb.error.log`.
- For the API alone, run `node api.mjs` from this folder. Check [server health](http://127.0.0.1:8080/health) on the PC.
- For OpenAI features, set `OPENAI_API_KEY` in the server environment or run `.\start.cmd -AI` to enter it privately. Stop the background API first if it is already running. Accounts and synchronization work without a key.

The server stores accounts in `finfloussi.sqlite` beside these files. Set `CLOUD_DB` to an absolute file path to use a different database. A fresh copy of this folder without the database starts empty. Restarting the service closes active sign-in sessions. Running the automated tests uses temporary data.

The default address is `127.0.0.1` on port `8080`. Set `PORT` to change the port. For Android, the USB helper forwards the phone's port 8787 to the PC API. Use the debug APK built without a Wi-Fi URL and authorize USB debugging. Unplugging the phone leaves the PC API available. The phone needs USB to reach this PC-only address.

## HTTP interface

Use JSON bodies with `Content-Type: application/json`. For protected requests, send `Authorization: Bearer <token>` with the token returned by login or registration. Avoid logging tokens and passwords.

| Request | Body | Access |
| --- | --- | --- |
| GET /health | None | Public |
| POST /register | email and password (12–256 characters) | Public, creates a free account |
| POST /login | email and password | Public |
| POST /profile | {} | Signed in |
| POST /logout | {} | Signed in |
| POST /sync | {"changes":[]} to fetch records | Premium |
| POST /coach | question and budget | Premium and AI key |
| POST /receipt | image as base64 | Premium and AI key |
| POST /voice | Audio payload defined in voice.mjs | Premium and AI key |

The terminal shows request methods, known paths and HTTP status codes. A 401 means credentials or a session were rejected. A 403 indicates a plan restriction. A 503 on an AI route means the server needs an API key.

Run `npm test` for the API test suite. Keep the database, credentials, and LAN keys private. Use a TLS reverse proxy for any deployment outside the PC.
