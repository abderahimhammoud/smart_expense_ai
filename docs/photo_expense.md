# AI-31 | Photo to expense

Plan and commit sequence

0. Check integration points and capture assumptions.
1. Pure Dart geometry, extraction and fictional regression tests.
2. Provider, local persistence, duplicate detection and fake pipeline tests.
3. Android-gated UI, picker and ML Kit adapters, demo assets and widget tests.
4. Android recovery, build checks, privacy and phone test plan.
6. README and measurement report. Phase 5 is optional and excluded from the offline release.

The package is smart_expense_ai. No OCR parser, AI badge, LLM client or picker dependencies exist. The main manifest declares no CAMERA permission. Keep delegated capture. The working tree already contains wallet changes including an ExpenseDraft route and AiLabsProvider with compile-time flags. Use those as integration points and leave Expense unchanged. Use wallet rates when available and the same defaults otherwise. Review is a single editable form to avoid asking for the same edits twice. Only synthetic documents belong in Git.
