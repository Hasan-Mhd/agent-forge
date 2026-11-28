# AgentForge

Offline-first Flutter Android app that takes a learner from zero to hero as an
**AI Automation & Agents Engineer** on the 2026 stack.

| | |
|---|---|
| App id | `com.hasanmohamad.agent_forge` |
| Version | 1.0.0 (build 7) |
| Android | minSdk 24 · targetSdk 35 · Material 3 |
| State | Riverpod 3 · go_router · Hive CE + SharedPreferences |
| Web | **https://hasan-mhd.github.io/agent-forge/** (same app, Flutter web build) |
| Network | Optional only — bring-your-own-key model calls; everything else is offline |

## What's inside

- **Roadmap** — 8 modules, 30 lessons (concept, architecture flow, copyable code,
  pitfalls, takeaways, 3-question knowledge check), skill radar, XP, levels, streaks, notes, bookmarks.
- **Labs** — Prompt & JSON Schema Debugger (with optional live run), Architecture Selector (12 scenarios),
  Token & Cost Estimator, RAG Chunking Lab (BM25), MCP Schema Builder (JSON Schema + FastMCP), Bug Hunt (10 traces).
- **Projects** — 6 portfolio projects with architecture diagrams, persisted checklists, snippets,
  README generator (Mermaid), resume bullets and demo checklists.
- **Interview** — 64-question Q&A bank, 8 system-design cases, spaced-repetition flashcards,
  STAR story builder, timed mock interview with readiness score.
- **Resources** — 50 verified courses, channels, docs and articles with filters and a study queue.
- Global search, 3-screen onboarding with a personalised plan, settings (theme, profile, reset, BYOK).

## Project layout

```text
lib/
  main.dart / app.dart        bootstrap (Hive, prefs, offline fonts), MaterialApp.router
  core/
    ai/                       BYOK: LlmClient (Anthropic, OpenAI, Gemini REST) + secure key storage
    router/app_router.dart    routes, onboarding redirect
    state/providers.dart      Riverpod notifiers for every persisted domain
    theme/ widgets/           Developer Dark / Light design system
  data/
    curriculum/               8 modules as const Dart data (+ models, registry)
    models/                   UserProgress (XP, streaks, skills), SRS scheduler, Day
    persistence/              KeyValueStore (Hive / memory), repositories
  features/
    roadmap/ lesson/ labs/ projects/ interview/ resources/ search/ onboarding/ settings/ shell/
test/                         logic, widget, layout-sweep and accessibility tests
tool/make_icon.py             launcher icon generator
```

## Develop

```bash
flutter pub get
flutter analyze
flutter test                       # 230+ tests
flutter run
```

Render screenshots of key screens (written as PNGs):

```bash
RENDER_OUT=build/renders flutter test test/render_screens_test.dart
```

Build the release APK (64-bit ARM phones):

```bash
flutter build apk --release --split-per-abi --target-platform android-arm64
```

Build the web version (served from GitHub Pages under `/agent-forge/`):

```bash
flutter build web --release --base-href /agent-forge/
```

The UI is responsive: phones get bottom navigation; from 840 px wide a navigation rail (with the brand from 1200 px), multi-column grids on the tab pages and a centred reading width for lessons, labs and other detail pages. Progress is
stored in the browser (IndexedDB / localStorage), so it stays on that browser and device.

## Notes

- Fonts (Plus Jakarta Sans, JetBrains Mono) are bundled in `assets/google_fonts/`; runtime fetching is disabled.
- Plus Jakarta Sans has no Greek glyphs — keep symbols like `Σ` in monospace text.
- API keys live only in Android encrypted storage (`flutter_secure_storage`), never in Hive or prefs.
- Release builds are currently signed with the debug key (no upload keystore yet), so they are for
  sideloading, not Play Store upload.
- Model names and prices in lessons and the cost lab reflect November 2026.
