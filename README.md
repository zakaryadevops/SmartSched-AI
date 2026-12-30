# SmartSched AI — Intelligent University Timetable Generator

An offline-first, responsive Flutter application built for a university Complex Computing Program (CCP). SmartSched AI solves real university timetabling problems using **Constraint Satisfaction (CSP)**, **Recursive Backtracking with Rollback**, **Minimum Remaining Values (MRV)**, **Forward Checking**, **Weighted Local Search Optimization**, and an **Offline Adaptive Heuristic AI Engine**.

---

## Features & Modules

- **Dashboard**: Real-time summary of teachers, courses, sections, classrooms, required vs scheduled lectures, latest fitness score, conflict counts, dataset readiness, and recent generation history.
- **Teacher Management**: Full CRUD, daily/weekly teaching hour limits, and an interactive weekly availability matrix enforced as hard constraints.
- **Course Management**: Theory & laboratory course catalog (with color coding and lecture duration) plus weekly section/teacher assignments (`course_requirements`).
- **Classroom Management**: Lecture halls and laboratories with capacities and room availability blocking.
- **Section Management**: Student cohorts, headcounts, and assigned course views.
- **Scheduling Configuration**: Configurable working days, daily time slots & break slots, iteration/time limits, algorithm toggles, and soft-constraint penalty weights.
- **Timetable Generator**: Background Dart Isolate execution with live progress updates, deterministic regeneration variations, independent validation status banner, algorithm telemetry, run comparison (current vs previous vs best), filterable color-coded weekly grid (All / Section / Teacher / Room), unscheduled task diagnostics, and saved history loader.
- **Optimization & Adaptive AI Analytics**: `fl_chart` visualizations for penalty breakdown, optimization convergence curve, daily schedule distribution, and teacher workload vs weekly caps, plus transparent Adaptive AI weight adjustments and actionable recommendations.

---

## Core Architecture

```text
lib/
├── app/
│   ├── app.dart                       # Root MaterialApp
│   ├── app_shell.dart                 # Responsive sidebar / rail / mobile navigation
│   └── theme.dart                     # Academic Navy / Blue / White Material 3 theme
├── core/
│   ├── constants/app_constants.dart
│   ├── database/
│   │   ├── app_database.dart          # SQLite schema (sqflite + sqflite_common_ffi), one-time seed
│   │   ├── database_tables.dart
│   │   └── sample_data.dart           # Feasible dataset: 9 teachers, 12 courses, 4 sections, 6 rooms
│   ├── utils/
│   └── widgets/                       # StatCard, SectionHeader, StatusBadge, TimetableGrid, dialogs
└── features/
    ├── models/                        # Pure Dart domain models
    ├── scheduling/
    │   ├── data/scheduling_repository.dart
    │   ├── engine/
    │   │   ├── scheduling_models.dart
    │   │   ├── constraint_validator.dart    # Incremental & independent full validator
    │   │   ├── backtracking_scheduler.dart  # MRV + Forward Checking + Backtracking + Rollback
    │   │   ├── optimization_engine.dart     # Soft-constraint evaluator + bounded local search
    │   │   ├── adaptive_ai_engine.dart      # Offline adaptive heuristic weight tuner
    │   │   └── scheduling_coordinator.dart  # End-to-end pipeline orchestrator
    │   └── presentation/providers/app_providers.dart
    ├── dashboard/
    ├── teachers/
    ├── courses/
    ├── classrooms/
    ├── sections/
    ├── config/
    ├── generator/
    └── analytics/
```

---

## Scheduling Algorithms Explained

### Hard Constraints (Strictly Enforced & Independently Verified)
1. No teacher overlapping lectures.
2. No classroom overlapping lectures.
3. No student section overlapping lectures.
4. Classroom capacity >= section student count.
5. Teacher availability (and room availability) respected across all occupied slots.
6. Laboratory courses must be assigned to laboratory rooms.
7. Teacher daily & weekly hour caps respected.
8. Lectures cannot overlap configured break slots or run out of bounds.
9. Every required lecture must be scheduled for a timetable to be labeled **Complete**.

### Backtracking + MRV + Forward Checking (`BacktrackingScheduler`)
- Expands `course_requirements` into atomic `LectureTask` items (supporting multi-slot contiguous labs).
- Precomputes unary-valid domains of `(day, startSlotIndex, classroomId)`.
- Selects the next lecture using **Minimum Remaining Values (MRV)** with deterministic tie-breaking:
  1. Smallest current valid domain size.
  2. Laboratory / longer duration lectures first.
  3. Degree heuristic (most unassigned tasks sharing teacher or section).
  4. Lexicographic `(courseCode, sectionCode, lectureNumber)`.
- Applies **Forward Checking** to prune conflicting future domains and trigger rollback on domain wipeout.
- Restores pruned domains and assignments via an explicit rollback trail.
- Tracks real telemetry: `visitedNodes`, `backtracks`, `iterations`, `elapsedMs`, `forwardCheckPrunings`, `domainWipeouts`, `mrvSelections`, and `peakDepth`.
- Enforces configurable iteration and time limits, preserving the best strictly valid partial schedule if no complete solution exists.

### Soft-Constraint Optimization (`OptimizationEngine`)
Initial configurable penalty weights:
- **Teacher scheduling gap**: `5.0` (break slots excluded from gap count)
- **Excessive consecutive classes**: `4.0` (beyond configured limit; breaks reset streak)
- **Uneven daily workload**: `3.0` (deviation exceeding 0.5h tolerance from daily mean)
- **Unnecessary room changes**: `2.0` (teacher and same-type section transitions on same day)

Fitness formula:
```text
Fitness = 100 / (1 + TotalPenalty)
```
Bounded local search explores single-lecture reschedules, room reassignments, and pairwise swaps, accepting strictly improving moves **only** if all hard constraints remain satisfied.

### Adaptive AI Engine (`AdaptiveAIEngine`)
This is a **transparent, offline adaptive heuristic system** (not a pretrained ML model):
1. Measures each soft constraint's percentage share of total penalty.
2. Adjusts penalty weights within safe `[min, max]` bounds (boosting dominant bottlenecks and gently pulling low-impact weights back toward defaults).
3. Evaluates candidate schedules using updated weights (both re-optimization and guided MRV regeneration).
4. Compares candidates using **standardized baseline weights** so improvements are genuine and never inflated by weight rescaling.
5. Emits concrete recommendations tied to actual teachers, rooms, and workload counts.

---

## SQLite Persistence

Tables created automatically with foreign keys enabled:
- `teachers`
- `teacher_availability`
- `courses`
- `sections`
- `classrooms`
- `course_requirements`
- `timetable_entries`
- `generation_history`
- `app_settings`

Realistic university sample data (9 teachers, 12 courses, 4 sections, 6 classrooms including 2 labs, and 20 weekly course requirements) is seeded **only once on first launch** and never overwrites user data on subsequent restarts.

---

## Running & Testing

### Prerequisites
- Flutter SDK (Dart `^3.13.3` compatible)

### Commands
```bash
# Install packages
flutter pub get

# Format & static analysis
dart format lib test
flutter analyze

# Run all unit, database & widget tests
flutter test

# Run the application (Windows desktop, Android, iOS, macOS, or Linux)
flutter run -d windows
# or
flutter run
```

> Desktop platforms (`windows`, `linux`, `macos`) automatically initialize `sqflite_common_ffi` for native offline SQLite storage.
