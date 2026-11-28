# AgentForge — Build Plan

Offline-first Flutter Android app that takes a learner from zero to hero as an
**AI Automation & Agents Engineer** (2026 stack). This file is the source of
truth for scope, architecture and phase gates. Each phase ends with
`flutter analyze` clean + relevant tests green, then a pause for review.

---

## 1. Decisions & deviations from the spec

| Spec item | Decision | Why |
|---|---|---|
| State management | **Riverpod 3** (`flutter_riverpod` `Notifier`) | Compile-safe providers, easy to override in tests. |
| Persistence | **`hive_ce` + `hive_ce_flutter`** for user data, **`shared_preferences`** for settings | `hive_ce` is the maintained drop-in fork of `hive` (the original `hive_flutter` 1.x is unmaintained and conflicts with current Dart). Data is stored as plain JSON-compatible maps, so no type adapters / codegen. |
| `flutter_markdown` | **`flutter_markdown_plus`** | Google discontinued `flutter_markdown` in 2025; `_plus` is the community-maintained continuation with the same API. |
| `google_fonts` | Used, but the font files are **bundled** in `assets/google_fonts/` and runtime fetching is disabled | The app is offline-first; typography must not depend on the network. |
| `INTERNET` permission | Declared | Needed for the optional BYOK live model calls (Phase 6). Course links open in the external browser via `url_launcher` + `<queries>`. |
| BYOK API key storage | `flutter_secure_storage` (added in Phase 6) | Keys must not sit in plain prefs/Hive. |

App id: `com.hasanmohamad.agent_forge` · minSdk 24 · targetSdk 35 · Material 3.

---

## 2. Architecture (feature-first MVVM)

```
lib/
  main.dart                 bootstrap: Hive init, prefs, fonts offline, ProviderScope
  app.dart                  MaterialApp.router + theme mode
  core/
    theme/                  AppColors, AppTypography, AppTheme (dark default + light)
    router/app_router.dart  go_router StatefulShellRoute, 5 branches
    widgets/                shared UI atoms (section headers, badges, cards)
  data/
    curriculum/
      models.dart           CurriculumModule, Lesson, FlowDiagram, CodeSample, QuizQuestion
      module_01..08.dart    the 8 modules (30 lessons), Markdown + code + quizzes
      curriculum.dart       registry + lookups (lessonById, nextLesson, totals)
    persistence/
      key_value_store.dart  abstract JSON store + Hive impl + in-memory impl (tests)
      progress_repository.dart  typed read/write of every persisted domain
    models/
      user_progress.dart    immutable progress snapshot (lessons, XP, streak, quiz, skills)
      srs.dart              SM-2 style scheduler (Again / Hard / Good / Easy)
  features/
    shell/                  bottom-nav scaffold
    roadmap/  labs/  projects/  interview/  resources/   (one folder per tab)
    lesson/                 lesson reader (Phase 3)
    settings/  onboarding/  (Phase 6)
```

### Persisted domains (Hive boxes)

| Box | Contents |
|---|---|
| `progress` | completed lesson ids, XP, streak (current / best / last active day), best quiz score per lesson, last opened lesson |
| `notes` | lessonId → note text |
| `bookmarks` | lesson + resource ids (study queue) |
| `labs` | lab sandbox inputs, lab best scores |
| `projects` | projectId → completed milestone ids, GitHub repo URL |
| `srs` | cardId → {ease, intervalDays, reps, lapses, dueEpochDay} |
| `star` | STAR stories (Phase 5) |

Settings (`shared_preferences`): theme mode, onboarding done, current level, target role.

### Skill radar
Eight axes, one per module. Axis value = 70% lesson completion + 30% mean best
quiz score for that module, 0–100.

### XP & streak rules
- Lesson complete: lesson XP (40–80, set per lesson). Quiz: +10 per correct
  answer the first time a better score is achieved (only the improvement pays).
- Streak: activity on consecutive local calendar days; a gap > 1 day resets to 1.

---

## 3. Curriculum (8 modules · 30 lessons)

Every lesson = Core Concept (Markdown) · Visual Architecture Flow (ASCII card) ·
copyable Code/Config sample(s) · Common Pitfalls · Key Takeaways · 3-question
Knowledge Check with explanations.

1. **Foundations** — LLM internals · model landscape & routing · structured outputs · APIs/webhooks/auth/backoff
2. **No/Low-Code Automation** — workflow architecture · n8n deep dive · Make & Zapier · business stack integrations
3. **Prompt & Context Engineering** — system prompts & patterns · context engineering · prompt versioning & regression tests
4. **RAG & Memory** — embeddings, vector DBs, hybrid search · chunking & reranking · agentic RAG · agent memory
5. **Tool Calling & MCP** — tool-calling mechanics · MCP deep dive · building MCP servers (FastMCP / TS)
6. **Agent Patterns & Frameworks** — workflows vs agents · core patterns · LangGraph · CrewAI · PydanticAI · provider SDKs
7. **Evals, Observability & Security** — agent evals · tracing & cost · security & guardrails
8. **Deployment & Monetization** — agents as APIs · Docker & cloud · freelancing / agency / job hunt

---

## 4. Phases & gates

| Phase | Scope | Gate |
|---|---|---|
| **1 — Setup & Theme** | Project, pubspec, bundled fonts, Android manifest (`INTERNET`, `<queries>` https), launcher icon, M3 dark/light theme, go_router 5-tab shell | `flutter analyze` clean, app boots to 5 tabs |
| **2 — Data & Persistence** | Hive/prefs repository, progress notifier (XP, streak, radar), SRS scheduler, all 8 modules authored | Unit tests for progress, streak, SRS, curriculum integrity |
| 3 — Roadmap & Lesson Reader | Home dashboard (radar, XP/streak, continue card), module list, reader with highlighting + copy, notes, bookmarks, knowledge check | Widget tests + overflow sweep at 320/390 dp |
| 4 — Labs | Prompt/JSON-Schema debugger, Architecture selector (12 scenarios), Token & cost estimator, RAG chunking lab, MCP schema builder, Bug Hunt (10 traces) | Logic unit tests per lab |
| 5 — Projects & Interview | 6 portfolio projects (diagram, checklist, snippets, README generator, resume bullets, demo checklist); 60+ Q&A, 8 system-design cases, flashcards (SRS), STAR builder, timed mock interview | Tests for checklists, SRS UI flow, mock scoring |
| 6 — Resources & Polish | Filterable resources (platform/cost/level), study queue, global search, 3-screen onboarding, settings (theme, reset, BYOK) | Tests for filters/search |
| 7 — Verification & Build | `flutter analyze`, `flutter test`, `flutter build apk --release` (arm64 split) | Zero warnings, APK built |

---

## 5. Status

- [x] Phase 1 — Setup & Theme
- [x] Phase 2 — Data Layer & Persistence + full curriculum
- [x] Phase 3 — Roadmap dashboard, module pages, lesson reader (132 tests incl. 320/390 dp sweep of all 39 screens)
- [x] Phase 4 — Six offline labs at `/lab/:id` with one-time XP awards (173 tests incl. lab logic + 320/390 dp sweep)
- [x] Phase 5 — 6 portfolio projects (`/projects/:id`) and Interview hub (`/prep/*`): 64 Q&A, 8 design cases, SRS flashcards (10 new/day), STAR builder, timed mock (199 tests)
- [x] Phase 6 — Resources (50 verified URLs, filters, study queue), global search, onboarding with redirect + personalised plan, Settings (theme, profile, reset, BYOK via secure storage with live run in the Prompt Debugger) — 221 tests
- [x] Phase 7 — Verification & build: `flutter analyze` clean, 224 tests passing (92.7% line coverage), light-mode 130%-text accessibility sweep, edge-to-edge system bars, corrupt-box recovery, clean release build `AgentForge-1.0.0-arm64.apk` with zero build warnings

**Release 1.0.0 complete.** Known follow-up: release builds are debug-signed — create an upload keystore before any Play Store submission.
