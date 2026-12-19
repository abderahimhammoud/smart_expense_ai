# AI-31 | Photo to expense

Plan and commit sequence

0. Check integration points and capture assumptions.
1. Pure Dart geometry, extraction and fictional regression tests.
2. Provider, local persistence, duplicate detection and fake pipeline tests.
3. Android-gated UI, picker and ML Kit adapters, demo assets and widget tests.
4. Android recovery, build checks, privacy and phone test plan.
6. README and measurement report. Phase 5 is optional and excluded from the offline release.

The package is smart_expense_ai. No OCR parser, AI badge, LLM client or picker dependencies exist. The main manifest declares no CAMERA permission. Keep delegated capture. The working tree already contains wallet changes including an ExpenseDraft route and AiLabsProvider with compile-time flags. Use those as integration points and leave Expense unchanged. Use wallet rates when available and the same defaults otherwise. Review is a single editable form to avoid asking for the same edits twice. Only synthetic documents belong in Git.

## Run on Android

Android builds include the scanner by default. Local scanning is the default for every plan. Signed-in Premium accounts can opt into image analysis using the configured coach server. A build with `--dart-define=PHOTO_EXPENSE=false` creates no scanner or scan controls. The native plugin dependencies are compiled into the app in either case.

In a debug build open Scanner and expand Utiliser un reçu de démo. Android Gradle stages assets/demo_receipts under the debug Flutter asset path only. Regenerate with `python tools/make_demo_receipts.py` after installing Pillow. Expected totals are 39.50 MAD (marche and incline), 120 MAD (restaurant) and 299 MAD (casque). The printed dates may eventually age out. Test without auto-save to see the recognized text.

## Premium image analysis

Enable **Scanner IA · Premium** before picking a photo. Only **Envoyer et analyser avec l’IA** sends the previewed image. The phone re-encodes it as JPEG and clears EXIF. The authenticated `/receipt` route checks the plan and forwards the image to OpenAI with `store: false`. The server needs the same OpenAI key as the coach and a model supporting image input. Image requests share the coach quota. Mask sensitive details before scanning.

Review the proposed purchases and amounts before saving. Probable duplicates start unchecked. A discrepancy between the printed total and the line sum triggers a warning. MAD, EUR and USD are supported. Selected rows commit together in SQLite. If photo retention is enabled, the first selected expense owns the shared local copy. Turn off the switch to scan locally after an online error.

## Local photo to expense

The delegated camera and gallery use image_picker at 1600 pixels maximum on either axis and quality 85. No CAMERA permission is requested or declared. Before the picker opens we record the source. On startup a pending pick triggers retrieveLostData once. A cancellation creates nothing. Recovery depends on the picker returning a file. It cannot restore edits from a review that was already open.

The Latin ML Kit recognizer runs asynchronously on a file, closes after every request and returns line boxes. Geometry groups rows when the vertical centers differ by less than 60% of the smaller line height. Reading order within a row is left to right. Extraction is pure Dart. The payment parser seeks the amount and recipient labels. For a tag the largest price near a currency wins. Other prices appear in review.

Receipt labels are ordered in _labels in lib/photo_expense/extraction.dart. Check the same row first and the next row second. Exclude cash, change, tax, discount and identifier rows. Candidate ranks start at 1 minus 0.009 per priority position. Add 0.03 for a lower row, 0.04 for repetition and 0.30 for item sum or HT plus TVA within 0.05. With no label, use a weak largest-number fallback. Calendar dates must be valid and in the range from 400 days ago through tomorrow, otherwise the result records a note and uses today.

Confidence adds 0.35 for a label, 0.30 for consistency, 0.15 for a clear winner, 0.05 for a valid date, 0.05 for a merchant and 0.10 for at least five rows. Different amounts within 0.05 rank points cap confidence at 0.55. These are heuristic weights, not calibrated probabilities. Tags and most payments require review.

The provider classifies the description and three longest item rows with existing user rules. Auto-save requires an enabled switch, at least 0.80 confidence, MAD, 0.50 to 50,000 inclusive and no duplicate. To respect the existing form validators, a missing or invalid description or tomorrow’s date also requires review. Duplicate checks use the calendar day, amount within 0.01 and at least 80% normalized Levenshtein similarity, plus a stable hash of the original normalized name, amount and day. Hash collisions can trigger extra review. EUR and USD always need confirmation. Wallet rates are shared while wallet capture is active. Otherwise scan settings store independent indicative defaults of 11 and 10 MAD respectively.

Routes.form presents the existing draft editor in a sheet. A reviewed save is confirmed. Auto-saves have a ten-second undo and a verification dot until marked in the edit form. Cancelled drafts never enter the expense list. Expense and scan history use separate storage writes, so a crash may leave an expense without its badge.

## Privacy and maintenance

photo_expense_v1 stores settings, pending source and up to 300 metadata entries with a 60-day age limit. The app prunes on initialization and expense changes. Raw OCR stays in memory for review. Android backup rules exclude the photo directory. The app releases the returned cache file after use. The original gallery image and camera app storage remain under their respective owners’ control. Opting in keeps an app-private JPEG up to 1024 pixels per side, keyed by expense ID. Deletion, expiry and clearing scan data prune those copies. Restoring a deleted expense does not restore a deleted image. Switching off retention affects new scans. Use Effacer les données de scan to remove prior copies without deleting expenses.

To extend labels, add normalized text to _labels, check _label and DocumentClassifier for overlaps, then add positive and exclusion examples in test/fixtures/photo_expense_fixtures.dart. For a new document type, extend DocumentType and DocumentClassifier, implement a pure extractor using OCR boxes, map its evidence and candidates into ExtractionResult and add low-confidence and duplicate tests. Keep persisted enum names stable.

## Phone acceptance record

Use airplane mode on the developer’s Android phone. Keep all real images, OCR, merchant names and screenshots out of Git. Use anonymous case numbers. Before editing, compare the proposed amount and currency with the printed total to the cent. Count a missing amount as incorrect. Record false auto-saves separately.

| Cases | Conditions | Correct | Incorrect | False auto-saves |
| --- | --- | --- | --- | --- |
| R01–R04 | Flat receipts including cash, change and tax | pending | pending | pending |
| R05–R06 | Low light and thermal print | pending | pending | pending |
| R07–R08 | Folded and crumpled paper | pending | pending | pending |
| R09–R10 | Tilted and long receipts | pending | pending | pending |
| P01–P03 | Single price, discount and shelf tag | pending | pending | pending |

Report correct receipts divided by 10 and correct tags divided by 3. Also test payment screenshots, handwritten notes, 12 MP portrait and rotated gallery photos, cancellation, denied access, missing camera, and activity destruction while the external picker is open. Repeat a scan after restart and check for Doublon probable. Confirm undo, edit, verification, deletion and clearing with retention both off and on. Inspect the app documents folder after each deletion. Verify normal startup with flags off and absence of demos in release. Latin OCR can miss handwriting, Arabic script, poor contrast, folds and unusual layouts.

## Engineering verification · 2026-12-16

| Phase | Main changes | Measurement |
| --- | --- | --- |
| 0 | Repository inspection and integration plan | Analyzer clean. The initial suite ran 282 passing tests and failed a wallet edit test. |
| 1 | ocr.dart, extraction.dart and synthetic boxes in test/fixtures | All 32 expected-total cases matched, including three deliberate no-amount cases. All 29 numeric cases matched the expected total. |
| 2 | photo_provider.dart and provider tests | Boundary, currency, duplicate, restart, cancellation, retention, undo and failure paths covered. |
| 3 | android_scan.dart, photo_screen.dart, app wiring, draft sheet, settings and demo generator | Four widget tests passed. |
| 4 | Android debug assets, EXIF, backup exclusions, storage cleanup and phone plan | JPEG test verified upright dimensions, the 1024 px cap and removal of the copy while preserving the original. |
| 6 | README, this record and integration checks | 68 photo tests and 411 repository tests passed in the final code run. Flutter analysis reported no issues. |

The working tree also changed during development. Intermediate checks caught syntax and integration errors, two scan regressions and a coach widget failure. The full rerun passed. Gradle initially rejected the debug source directory provider. It now receives a concrete directory. A settings-only permission plugin required an extra SDK download, so the Android activity now opens app settings directly. The debug APK built with PHOTO_EXPENSE=true passed archive validation and contained the scanner, bundled Latin model and four demo images. The merged debug manifest did not declare CAMERA.

The 32/32 result measures extraction from fictional OCR rows only. No Android device was attached. Camera accuracy, manual timing, process recovery on hardware and release packaging remain unmeasured. Multi-pick and optional online analysis are outside this implementation.
