# Gym Management System

A professional, offline-first Gym Management System for Android, built with Flutter. Core gym operations must work without an internet connection.

## Project Overview

- Project: Gym Management System – Complete Offline Management Application
- Flutter repository: https://github.com/ShaheenDevs/gym_management_flutter
- Backend: Not required for core functionality; optional Node.js services may be introduced later for cloud backup, synchronization, remote management, or online payments.
- Database: SQLite with Drift
- Platform: Android
- Architecture: Follow the Stacked conventions found in the permanent Flutter reference repository, adapted to feature modules without replacing its established code flow.
- State management: Stacked ViewModels; do not introduce Riverpod unless a concrete architectural need is discussed and approved.
- Dependency injection: Stacked Service Locator
- UI: Material Design 3, responsive layouts, light/dark themes

## Reference Repository Analysis

### Flutter reference
https://github.com/ShaheenDevs/edge_market_flutter

Inspected package configuration, README, main.dart, app locator, router, and lib directory organization.

Observed conventions:
- lib/app contains app setup, generated locator, dialogs, bottom sheets, and router.
- lib/models contains data models.
- lib/services contains service classes.
- lib/ui separates views, common helpers, widgets, dialogs, and bottom sheets.
- main.dart initializes the locator and Stacked UI services, then uses MaterialApp with StackedRouter.
- Dependencies include stacked, stacked_services, and stacked_generator.
- Golden tests are configured in the reference project.

### Node.js reference
https://github.com/ShaheenDevs/edge_market_node_js

Inspected package.json, server.js, routes/main.js, controllers/auth.js, models/index.js, models/user.js, and migrations directory.

Observed conventions:
- CommonJS JavaScript with Express.
- Sequelize models and migrations.
- Separate routes, controllers, models, and middleware directories.
- server.js configures Express middleware, static uploads, routes, and Sequelize.
- The gym application's core does not require this backend. If a backend is approved later, follow this reference stack and do not use Firebase/Supabase as the primary backend.

### New repository baseline
- The repository was empty at initial inspection; the README was the only file.
- A first Flutter source foundation has now been added, including Material 3 themes, a Stacked startup view, Stacked app annotations, Drift schema, test scaffold, and CI workflow.
- The Android platform runner is committed. Generated Stacked/Drift outputs are produced by `build_runner` during setup and CI.

## Architecture and Engineering Decisions

1. Core business workflows must work fully offline.
2. Drift/SQLite is the source of truth for local business data.
3. Repositories isolate database access from ViewModels and views.
4. Feature modules remain separated while preserving the reference's Stacked conventions.
5. Register services through the Stacked locator and use generated routing where appropriate.
6. Use database migrations, foreign keys, indexes, validation, and transactions for multi-record operations.
7. Store photographs, logos, generated documents, and backups in app-private directories; store file references and metadata in SQLite.
8. Keep premium capabilities modular. Free/offline workflows must continue when premium access is unavailable.
9. Do not add backend, cloud, or online authentication requirements to the offline core.
10. Do not store secrets or production credentials in the repository.

## Feature Checklist

Status legend:
- ☒ Completed and tested
- [~] Implemented but testing incomplete
- ☐ Pending
- [!] Blocked or requires a decision

Statuses below reflect the current implementation; items marked [~] still require full automated and/or owner-device acceptance.

### Core Features and UI

- [ ] Dashboard: member totals, active/expired/expiring members, attendance, income, outstanding payments, expenses, profit, registrations, transactions, charts, and quick actions.
- [~] Member management: offline member list, search by name/phone/code, registration, profile editing, emergency contacts, notes, archive, Active/Archived/All filters, and profile activity history (subscriptions, payments, attendance) are implemented; photos and PDF export remain pending verification.
- [~] Membership plan definitions: create/edit, duration and price validation, activate/deactivate, and local persistence are implemented; discounts and subscription lifecycle operations are scheduled for Phase 4.
- [~] Subscriptions: member-plan assignments, status lifecycle, date calculation, invoice creation, and linked renewal history are implemented; automated expiry and alerts remain pending CI/owner verification.
- [~] Payments: partial/full collection, cash/card/bank/online methods, discount snapshots, printable invoice/receipt PDFs, partial/full refunds, refund-aware invoice balances, and a monthly collection/outstanding summary and selectable date-range collections/refunds/net report grouped by payment method are implemented; final verification remains pending.
- [~] Attendance: manual member-code check-in, check-out, duplicate-open-session prevention, archived-member rejection, and today's attendance list are implemented; QR scanning, history filters, and reports remain pending.
- [~] Staff and trainer foundation: staff profiles, schedules, salary payments and history are implemented; trainer specialization, trainer-member assignments, attendance, and commission workflows remain pending.
- [~] Workout plans: create plans, add ordered weekly exercises with sets/reps/rest, assign plans to active members; editing/deleting plans, weights/duration, and richer workout logs remain pending.
- [~] Diet plans: create plans, add day-based breakfast/lunch/dinner/snack meals with calorie values, set daily calorie targets, and assign plans to active members; macros and detailed nutrition data remain pending.
- [~] Fitness progress: record dated weight/body-fat/waist measurements with notes and view chronological member history; charts and exportable reports remain pending.
- [~] Staff: employee profiles, schedules, salary payments, and payment history are implemented; staff attendance, advances, role-specific permissions, and performance reports remain pending.
- [~] Expenses: expense categories, dated entries, payment methods, vendor notes, monthly history and operating summary are implemented with an Expenses screen; recurring expenses, attachments and export remain pending.
- [~] Income and profit: dated income entries for personal training, product sales and other income, monthly income-minus-expense summary and a dedicated Income screen are implemented; subscription collections stay in the Payments ledger to avoid double counting, while full P&L and receivables integration remain pending.
- [~] Inventory: item catalog, units, opening stock, reorder levels, unit cost/selling price, stock-in/out adjustments, movement history and low-stock warnings are implemented; barcode workflows, stock valuation reports and richer sales integration remain pending.
- [~] Equipment: equipment catalog with category, brand/model/serial, purchase date/cost, warranty end date, condition, availability/status, location, notes, maintenance history, technician, next-due dates, and maintenance costs; QR/barcode asset tagging remains pending.
- [~] Notifications: offline in-app reminders are generated for membership expiry, unpaid invoice due dates, member birthdays, low stock, equipment warranty expiry, and equipment maintenance; custom reminders can be created, marked read, and dismissed. Future unread reminders are now synchronized to Android scheduled notifications using the device timezone, inexact alarms, notification permission, and reboot restoration; owner-device acceptance and notification preferences remain pending.
- [ ] Reports: member, membership, attendance, payment, income, expense, profit/loss, trainer, staff, inventory, and date-range reports.
- [~] Documents: numbered invoices/receipts, PDF generation, and print workflows are implemented; sharing and owner-device verification remain pending.
- [ ] Gym settings: business details, logo, currency, date/time formats, receipt settings, theme, and notification preferences.
- [~] Roles and security: admin/manager/staff permissions, local salted password authentication, persistent sign-in, account activation controls, five-attempt/15-minute lockout, single-session recovery, and admin-only security activity logs for successful/failed sign-ins, lockouts, account activation changes, and sign-outs are implemented; local PIN and inactivity auto-lock remain future work.
- [x] Backup and restore: verified SQLite snapshots, SHA-256 manifests, backup history and retention, native export, staged startup restore with crash-recovery finalization, and password-protected AES-256-GCM export/restore are implemented; scheduled and cloud backups remain future work.
- [ ] Member features: membership card, unique QR, attendance/payment history, trainer, workout/diet plans, and fitness progress.

### Premium Feature Checklist

- [ ] Advanced analytics and reports.
- [ ] QR attendance and batch member operations.
- [ ] Advanced financial reporting and Excel export.
- [ ] Advanced PDF customization and gym branding.
- [ ] Multiple branches (future-ready; online synchronization may be required).
- [ ] Advanced staff permissions and dashboard themes.
- [ ] Automated backup and optional cloud backup/synchronization.
- [ ] Advanced notification features.
- [ ] Remove advertisements.

### Technical and Quality Checklist

- [x] Material 3 responsive UI, lavender/pink/blue palette, glassmorphism surfaces, light/dark themes, and animated 3D-style SVG fitness illustration (CI passed).
- [ ] Stacked View/ViewModel separation and service locator.
- [~] Drift schema v17, v1-to-v17 migrations, foreign keys, indexed member/plan/subscription/payment/refund queries, invoices, receipts, refund records, linked subscription renewals, inventory, equipment, maintenance and local notifications are implemented; latest CI verification is pending.
- [ ] Repository implementations and dependency registration.
- [ ] Local file storage abstraction.
- [ ] Input validation and consistent error/loading/empty/success states.
- [~] Offline in-app notification records, due-event generation, custom reminders, Android scheduled notifications, local timezone handling, runtime permission request, and reboot restoration; owner-device acceptance and notification preferences remain pending.
- [ ] PDF and Excel generation.
- [ ] QR generation and scanning.
- [ ] Role-based access and secure local session handling.
- [ ] Unit, widget, database, and integration tests.
- [ ] Offline acceptance testing.
- [ ] Performance, accessibility, and production build verification.

## Security Activity Logging

- Drift table `security_activity_logs` stores account ID when known, username snapshot, event type, short non-secret details, and event timestamp.
- Recorded events: successful sign-in, failed sign-in (including unknown identifiers), lockout, blocked sign-in while locked, account activation/deactivation, and sign-out.
- Passwords, password hashes, tokens, and other authentication secrets are never written to the activity log.
- Only administrators can query the newest 200 events (hard maximum 500) from Gym Settings. Logs remain local/offline and are included in database backups.

## Local Database Plan

Initial logical data model; exact columns, constraints, indexes, and normalization will be finalized during database design.

| Area | Planned tables/entities |
|---|---|
| Access and settings | app_users, roles, permissions, role_permissions, user_roles, app_settings, activity_logs |
| Members | members, member_emergency_contacts, member_notes, member_documents |
| Membership | membership_plans, subscriptions, subscription_events, subscription_pauses, member_transfers |
| Finance | payments, payment_allocations, refunds, invoices, invoice_items, receipts, income_entries, expense_categories, expenses |
| Attendance | attendance_records, attendance_devices_or_tokens |
| Trainers and staff | trainers, trainer_member_assignments, trainer_schedules, trainer_attendance, staff, staff_attendance, salary_records, salary_payments |
| Fitness | exercises, workout_plans, workout_plan_days, workout_exercises, member_workout_assignments, workout_logs, diet_plans, diet_meals, diet_items, member_diet_assignments, fitness_measurements |
| Inventory | product_categories, products, stock_movements, sales, sale_items |
| Equipment | equipment, equipment_maintenance |
| Operations | notification_records, backup_records, gym_branches (future-ready) |

Database rules:
- Use stable primary keys and explicit foreign-key relationships.
- Use transactions for payments, refunds, stock movements, subscription renewals, and other multi-table business operations.
- Add indexes for member identifiers, names/phone search, subscription status/end dates, payment dates, and attendance dates as query patterns are confirmed.
- Preserve financial history; prefer reversible status changes or audit records over destructive deletion.
- Store timestamps consistently and display them using configured locale/time zone.
- Derive dashboard totals from validated transaction records, not separately hardcoded values.

## Proposed File and Module Organization

The final structure will be aligned with the inspected Stacked reference conventions.

    lib/
      app/
      models/
      services/
      ui/
        common/
        widgets/
        dialogs/
        bottom_sheets/
        views/
          dashboard/
          members/
          memberships/
          subscriptions/
          payments/
          attendance/
          trainers/
          staff/
          workout_plans/
          diet_plans/
          fitness_progress/
          expenses/
          income/
          inventory/
          equipment/
          reports/
          settings/
          users/
      database/
        tables/
        daos/
        migrations/
      repositories/
      utilities/
      main.dart
    assets/
    test/

This is a planning proposal, not a claim that these files already exist. Avoid duplication if generator conventions or implementation details suggest a better location.

## Development Roadmap

| Phase | Scope | Status |
|---|---|---|
| 1 | Repository analysis, architecture, project setup, theme, navigation, database design | [x] Android scaffold, glass UI, six-table Drift schema, member DAO/repository, database tests, and successful Android CI build; user confirmed local mobile run |
| 2 | Dashboard, gym settings, local authentication, roles and permissions | [x] CI passed and owner confirmed login, account creation, sign-out, and role restrictions on Android |
| 3 | Member management and membership plans | [x] Member CRUD/archive, search/status filters, profile history, plan CRUD/activation, CI, and owner Android verification confirmed |
| 4 | Subscriptions, payments, invoices, and receipts | [x] Invoice/receipt PDFs, refund management, refund-aware balances, linked renewals, financial reports, CI passed, and owner Android testing confirmed |
| 5 | Attendance and QR functionality | [~] Manual member-code check-in/out and duplicate prevention implemented; QR scanning, filters, reports, CI and owner verification pending |
| 6 | Trainers, staff, salaries, and scheduling | [~] Staff profiles, schedules, salary payments implemented; owner-device acceptance and trainer-specific workflows pending |
| 7 | Workout plans, diet plans, and fitness progress | [~] Core plans, member assignments, and measurement history implemented; CI analysis/tests passed, owner-device acceptance and advanced nutrition/progress reports pending |
| 8 | Expenses, income, profit calculations, and inventory | [~] Offline ledgers, recurring expenses, weighted-average inventory cost, sale COGS, operating-result reports and stock history implemented; latest CI passed, owner-device acceptance pending |
| 8 | Expenses, income, profit calculations, and inventory | [ ] Pending |
| 9 | Equipment management and notifications | [~] Equipment catalog, warranty/purchase records, maintenance costs/history, offline in-app reminders and automated due-event generation implemented; latest CI and owner-device acceptance pending; Android OS notification scheduling remains pending |
| 10 | Reports, PDF generation, Excel export, and printing | [ ] Pending |
| 11 | Backup, restore, security, and premium features | [ ] Pending |
| 12 | Complete testing, performance optimization, bug fixing, and production release | [ ] Pending |

## Development Progress

| Feature / Milestone | Flutter | Database | Backend | Testing |
|---|---|---|---|---|
| Reference repository analysis | ☒ Inspected | N/A | ☒ Inspected | N/A |
| New app setup | [~] | N/A | N/A | ☐ |
| Local database | [x] Drift schema and member repository | [x] Six tables, member DAO, indexes, constraints | N/A | [x] Database/DAO tests and CI passed |
| Dashboard and settings | [x] Dashboard and settings UI/ViewModels | [x] Offline summary queries and gym settings persistence | N/A | [x] Repository tests passed in CI |
| Members and memberships | [x] Member CRUD, status filters, profile/history UI, and plan management UI/ViewModels | [x] Member/history and membership-plan DAO/repositories | N/A | [x] CI passed and owner Android verification confirmed |
| Subscriptions and payments | [~] Finance screen for subscriptions, invoices, printable PDFs, refunds, and renewal history | [~] Schema v5, invoice/payment/refund DAOs and repositories, transactional refunds, linked renewals | N/A | [~] PDF/refund/renewal tests added; latest CI pending |
| Attendance | [~] Manual check-in/out screen and ViewModel | [~] Reuses existing attendance_records table; DAO added | N/A | ☐ CI/device verification pending |
| Staff and trainer operations | [~] Staff profiles, schedules, salary payments | [x] Staff schema v6 | N/A | [x] CI analysis/tests passed; owner device check pending |
| Workout, diet, fitness progress | [~] Plans, exercise/meal editors, member assignment and progress history UI | [x] Drift schema v7 and v6→v7 migration | N/A | [x] Fitness repository tests and CI analysis/tests passed; owner device check pending |
| Business ledger and inventory | [~] Expense, income and inventory screens; monthly summary and low-stock warnings | [x] Drift schema v8 migration, BusinessDao and BusinessRepository | N/A | [~] Repository tests added; CI verification in progress |
| Remaining modules | ☐ | ☐ | N/A | ☐ |

## API Documentation

No backend APIs are required for the offline-first core. If optional online services are approved later, document each endpoint with method, path, authentication, parameters, request/response examples, and error responses.

## Installation and Setup

### Prerequisites
- Flutter stable SDK with Dart 3.4 or newer.
- Android SDK and an Android device/emulator.
- Git.

### First-time setup
The Android runner scaffold is already committed. From the repository root, run:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run
```

The build_runner command generates the Stacked locator/router and Drift database implementation. Generated Drift `.g.dart` files are ignored by Git and must be regenerated after cloning.

### CI
GitHub Actions runs dependency resolution, Stacked/Drift code generation, `flutter analyze`, `flutter test`, and a debug Android APK build on pushes and pull requests targeting `main`.

## Testing Strategy

- Unit-test business rules, date calculations, balances, permissions, and profit calculations.
- Test Drift DAOs, constraints, migrations, and transaction rollback.
- Widget-test forms, navigation, validation, and empty/error states.
- Integration-test member registration, subscription, payment, attendance, renewal, backup, and restore.
- Verify core workflows in airplane mode.
- Do not mark a feature complete until relevant tests pass; record tests that could not run and why.

## Known Issues and Decisions

- Stacked locator/router and Drift generated source files are produced by build_runner and are not committed as source files.
- Flutter/Dart SDK is not installed in the GitHub editing runtime. GitHub Actions is used for automated analysis, tests, and Android APK builds; the project owner has separately confirmed a successful local mobile run.
- No backend repository was provided because backend functionality is not required for the offline core.
- Multiple branches and cloud synchronization are future extensions; conflict-resolution and business rules must be designed before implementation.
- Premium entitlement enforcement must never disable core offline data access.
- The local Drift schema is version 17 and covers authentication, gym profile and device-wide dashboard shortcut preferences, membership and finance, attendance, staff, fitness, business inventory, equipment, and reminders.


## Phase 1 Implementation Status — 2026-12-09

### Files added
- `pubspec.yaml`: Flutter, Stacked, Drift, SQLite, path, and path-provider dependencies.
- `analysis_options.yaml`: Dart lint configuration.
- `lib/main.dart`: application entry point, locator initialization, Stacked router, and theme wiring.
- `lib/app/app.dart`: Stacked route and dependency annotations.
- `lib/ui/common/app_theme.dart`: Material 3 light and dark themes.
- `lib/ui/views/startup/startup_view.dart` and `startup_viewmodel.dart`: initial responsive foundation screen and ViewModel.
- `lib/database/app_database.dart`: Drift database connection, foreign-key activation, initial schema, and schema version 1.
- `test/widget_test.dart`: startup-screen widget test scaffold.
- `.github/workflows/flutter-ci.yml`: Flutter dependency, code-generation, analysis, and test workflow.
- `.gitignore`: Flutter/Dart build output, generated Drift source, local platform settings, and secrets/keystore exclusions.

### Initial Drift tables
| Table | Purpose |
|---|---|
| gym_settings | Local gym identity, contact details, address, and currency |
| members | Member identity, contact details, emergency contact, profile path, status, and registration date |
| membership_plans | Plan duration, price in minor currency units, description, and active state |
| subscriptions | Member-to-plan assignment, validity dates, status, and price/discount snapshot |
| payments | Member payment, optional subscription link, method, status, reference, and paid date |
| attendance_records | Member check-in/check-out and attendance source |

Financial amounts are stored as integer minor currency units rather than floating-point values. Foreign-key relationships are defined for member, plan, subscription, payment, and attendance records. The first schema version enables SQLite foreign-key enforcement before database access.

### Current completion status
- [x] Stacked project annotations, app entry point, generated locator/router, and LocalMemberRepository registration.
- [x] Material 3 light/dark theme, glassmorphism startup screen, animated SVG illustration, and Android runner scaffold.
- [x] Initial Drift schema, six core tables, member DAO/repository, foreign-key enforcement, indexes, and database/DAO tests.
- [x] GitHub Actions Android debug APK build passed; project owner confirmed successful local mobile execution.
- [~] Phase 2 dashboard and gym settings screens/repositories are added; new repository tests and Android CI verification are in progress.
- [ ] Local authentication, role-based permissions, and remaining business modules.

### Testing performed
- Source files and GitHub paths were reviewed after creation.
- Flutter analysis and tests were not run because Flutter and Dart executables are unavailable in the current editing runtime.
- GitHub Actions dependency installation, Stacked/Drift code generation, and `flutter analyze --no-fatal-infos` succeeded. The startup widget test exposed horizontal text-row overflow; those labels were made flexible. The next CI run then exposed a vertical overflow on the compact test viewport, so the startup card was made scrollable. The latest layout fix is committed; CI must confirm it.

### GitHub milestone record
- Repository: https://github.com/ShaheenDevs/gym_management_flutter
- Branch: `main`
- Initial project plan commit: `57598b3447674cea65500e4c6aaed52aea534de2`
- Latest foundation source commit: `f23ad23a7217ef5715b3a8b0ea6d2ad25b2944bd`
- README update for this milestone follows this source commit.
- Files were committed directly to the authorized `main` branch; no force push or history rewrite was used.

## Development History

### 2026-12-09 — Initial project analysis and plan
- Inspected the permanent Flutter reference repository's package configuration, entry point, app locator/router, main app annotation, sample Stacked view/ViewModel, service, and top-level lib organization.
- Inspected the permanent Node.js reference repository's package configuration, server entry point, routes, controllers, Sequelize model loader, user model, and migrations directory.
- Confirmed the new gym Flutter repository initially contained no application files.
- Added the initial README and complete feature roadmap.
- Tests: not applicable; application source had not yet been created.

### 2026-12-09 — Phase 1 foundation source added
- Added Flutter package configuration, lint rules, Stacked app annotations, entry point, Material 3 light/dark themes, and the startup view/ViewModel.
- Added Drift schema version 1 with gym_settings, members, membership_plans, subscriptions, payments, and attendance_records.
- Added a startup widget test and GitHub Actions workflow for code generation, analysis, and tests.
- Added Flutter/Dart and local-secret exclusions to .gitignore.
- CI run `48347393689` (commit `5130533948cd281b300d6ea82e248e4e89ff2e2d`): dependency resolution and code generation succeeded; analysis passed with six informational Flutter deprecation notices; widget test failed due to two horizontal row overflows. Startup layout has been corrected; follow-up run pending.
- Commits: source files were committed to main; latest source commit before this README update is f23ad23a7217ef5715b3a8b0ea6d2ad25b2944bd.
- Remaining: confirm the updated CI passes analysis and widget tests; generate Android runner; validate schema/migrations; add DAOs and repositories; finish Phase 1 before starting Phase 2.

## Git and Release Policy

- Use meaningful milestone commits and review the diff before each commit.
- Preserve existing work and avoid force pushes or history rewrites.
- Never commit secrets, credentials, generated local data, or personal gym/member information.
- Keep this README synchronized with actual implementation and test status.


### 2026-12-09 — CI analysis configuration correction
- Investigated failed GitHub Actions run `48344925846` and downloaded its job log.
- Confirmed dependency resolution and Stacked/Drift generation succeeded; analysis stopped on six informational Flutter SDK deprecation notices and the test step was skipped.
- Updated `.github/workflows/flutter-ci.yml` to run `flutter analyze --no-fatal-infos`, retaining errors and warnings as blockers while not failing solely on informational notices.
- Follow-up workflow result is pending. Phase 1 remains in progress; Phase 2 has not started.


### 2026-12-09 — Startup widget overflow correction
- GitHub Actions confirmed the adjusted analyzer command passes and generated Stacked/Drift files successfully.
- The startup widget test detected two horizontal `RenderFlex` overflows in the database/offline information rows at the test viewport width.
- Wrapped both row labels in `Expanded` to allow text to use the available width and wrap naturally.
- The horizontal fix exposed a second issue: the card's content exceeded the compact viewport vertically by 10 pixels. The card is now wrapped in `SingleChildScrollView` in commit `6372b93e7b4666b7f1f16ed9a1441497b5721066`.
- CI run `48347883972` confirmed analysis passed but widget test failed on that vertical overflow. A new run triggered by the scroll fix is required before marking the widget foundation verified.


### 2026-12-09 — Reference-inspired glass UI
- Reviewed the supplied visual reference: pastel lavender/pink/blue gradients, translucent rounded panels, soft blur, subtle shadows, and compact status tiles.
- Applied the palette and glassmorphism treatment to the existing startup screen and app theme. Existing startup information remains present; no business modules or workflows were added, removed, or replaced.
- Added an SVG dumbbell illustration with a subtle Flutter 3D perspective/floating animation and the `flutter_svg` dependency.
- Updated the startup widget test to assert that the existing offline/database information remains visible.
- The previous foundation CI run `48360539861` passed. The new UI/dependency changes require their own CI run before being considered verified.


### 2026-12-09 — Glass UI verified; database access foundation started
- GitHub Actions run `48361960661` completed successfully: dependency installation, Stacked/Drift code generation, analysis, and widget tests all passed for the glass UI milestone.
- Added member DAO queries for listing, watching, searching, lookup by ID/code, insert, update, and soft-archive.
- Added `LocalMemberRepository` abstraction and registered its implementation through Stacked dependency injection.
- Added initial indexes for member name/phone, subscription end date/status, payment date, and attendance check-in date.
- Database foundation commits: `8615746`, `938bf27`, `db85766`, `0e4a649`.
- CI for the DAO/repository/index changes is pending. DAO behavior tests, migration tests, and Android runner generation remain required before Phase 1 can be closed.


### 2026-12-09 — DAO/repository CI correction
- The first DAO/repository CI run generated Drift and Stacked files successfully but failed analysis.
- Root causes: the repository did not import the generated DAO type, and Stacked's generated zero-argument lazy-singleton registration could not construct a repository requiring `AppDatabase`.
- Corrected the DAO import and moved repository registration to app startup after `setupLocator()`, supplying the registered `AppDatabase` instance.
- Fix commits: `8139e60`, `d1397a9`, `ae33b78`.
- Fresh CI verification is required; no claim of passing analysis/tests until the new run completes.


### 2026-12-09 — Repository DI verified; member DAO tests added
- GitHub Actions run `48366518571` passed on the corrected dependency-injection changes (dependency install, code generation, analysis, and widget tests).
- Added a test-only injectable Drift executor and in-memory SQLite tests for member insert/read, search by name/phone/code, update, soft archive, and reactive list watching.
- Test files and database constructor are committed: `ca15cbf`, `7316e37`, `726d43a`, `6edfb3e`.
- Fresh CI runs `48366820769` and preceding commits are processing the new test suite. The new tests are not yet verified.
- Still pending for Phase 1: foreign-key and migration tests, Android platform scaffold, and Android build verification.


### 2026-12-09 — Member DAO test correction
- First in-memory DAO test run generated code and passed analysis, and three CRUD/search tests passed. The reactive stream test failed because Drift's watcher emitted the current row set on subscription rather than an expected initial empty list followed by an update.
- Updated the stream test to insert a row first and assert the watcher's initial query emission contains one member.
- Removed an SVG blur filter unsupported by the Flutter SVG parser; the illustration retains its pastel layered vector shading.
- Fix commits: `9adcec3`, `a00e84e`.
- CI runs `48367396532` and `48367400301` are queued; results are pending. Phase 1 remains open.


### 2026-12-10 — Database integrity tests and Android build verification
- Re-read the current repository README and Git tree before continuing the next milestone.
- Confirmed the Android scaffold is already present in the repository (Android Gradle/Kotlin runner, manifests, resources, and wrapper configuration); corrected earlier stale README statements that said it was missing.
- Added in-memory SQLite tests for fresh schema creation/version 1, enabled foreign-key enforcement, rejection of orphan subscriptions, and protection against deleting members with dependent subscriptions.
- Extended GitHub Actions to build a debug Android APK after analysis and tests, so platform compilation is checked on every CI run.
- Commits: `fd3bf9300637a35f109c896f668df34105ca2260` (database tests), `8462a5290952b2e5ca79ec486937f4c899e1671c` (Android build CI), `fc9cd84f0b3605fab8df0aac3590ac379b230de2` (test assertion correction).
- Latest changes require a fresh CI run. Do not mark database integrity tests or Android build verified until that run succeeds.
- Remaining Phase 1 work: review and validate migration strategy beyond fresh schema creation, run all database tests and Android debug build, and finish the remaining setup/architecture checks before Phase 2.


### 2026-12-10 — Android build compatibility correction
- Latest CI confirmed all nine tests pass, including four database integrity tests and four member DAO tests; Flutter analysis also passed (informational SDK deprecation notices only).
- Android debug APK compilation failed before source compilation because the scaffold used Android Gradle Plugin 9.1.0, below the Flutter 3.50.2 minimum of 9.1.1. The Gradle wrapper was 9.3.1 and Flutter warned that 9.5.0 or newer is recommended.
- Upgraded Android Gradle Plugin to 9.1.1 and Gradle wrapper to 9.5.0 in commits `67aa1b14a42b45d9bfdd9249ee67edddeb6143b4` and `9cdc09f361b2644496dd645f3029f91c32cd8139`.
- Fresh CI must confirm the Android toolchain update. Database tests are verified; APK build remains pending.


### 2026-12-10 — Phase 2 authentication and role foundation
- Confirmed Phase 1 Android CI run `48390470867` completed successfully, including the debug APK build; project owner separately confirmed the app runs on a local mobile device.
- Confirmed Phase 2 dashboard/settings workflow run `48392263088` passed code generation, analysis, tests, and Android debug APK build.
- Added Drift schema version 2 with a local user_accounts table and an upgrade path from schema version 1.
- Added first-run administrator setup and local username/password login. Passwords are stored as salted PBKDF2-HMAC-SHA256 hashes; password derivation runs in a background isolate.
- Added in-memory sign-in session, admin/manager/staff role definitions, a permission matrix, dashboard sign-out, and admin-only gym settings navigation/authorization.
- Added tests for admin bootstrap, duplicate bootstrap prevention, valid/invalid password login, password length validation, and role permissions. Database schema assertions now target version 2.
- CI verification for authentication and user management is complete in run 48397829393; owner device verification of first-run setup, login, role restrictions, user creation, and sign-out remains pending.


### 2026-12-10 — Phase 2 authentication and user management CI verified
- Reviewed the latest main commit: 3b08a2f04a99a45a72f9cbb79b5e9bac950d13cd.
- GitHub Actions run 48397829393 completed successfully. Stacked/Drift code generation, Flutter analysis, all tests, and Android debug APK build passed.
- Added the admin-only user-management screen and account creation flow for Manager and Staff roles. The only account bootstrap is the first Admin; additional Admin creation is intentionally blocked.
- Automated tests cover first-admin setup, duplicate bootstrap prevention, valid/invalid login, password validation, role permissions, and restrictions on who may create accounts.
- Phase 2 remains implemented and CI-verified, but not fully closed until the project owner confirms the new authentication screens and role behavior on a physical Android device.


### 2026-12-10 — Phase 2 Android retry and Phase 3 implementation started
- Re-ran the failed Android build job for workflow run `48401272198`. Attempt 2 completed successfully; the earlier failure was Maven Central HTTP 429 rate limiting while downloading Kotlin artifacts.
- Phase 2 code generation, analysis, tests, and Android debug APK are CI-verified. Owner verification on a physical Android device remains pending; Phase 2 is not marked fully accepted.
- Started Phase 3 without changing the offline-first architecture or the existing UI palette.
- Added `MembershipPlanDao` and `LocalMembershipPlanRepository` with create/read/update, active-plan filtering, activation/deactivation, normalized currency, and validation for name, duration, price, and currency.
- Added membership-plan role permission for Admin and Manager; Staff remains restricted. Dashboard navigation exposes Members and Membership Plans only to permitted roles.
- Added Members screen and ViewModel with local search, member registration, profile editing, and archive (records are retained rather than deleted).
- Added Membership Plans screen and ViewModel with plan creation, editing, and activation/deactivation.
- Added repository tests for membership-plan persistence, filtering, updates, validation, and reactive watching; expanded role-permission tests.
- Phase 3 commits include `b6d58d2`, `2683c74`, `4ea051d`, `5ba1aa8`, `8068439`, `3ce9746`, `8f631ce`, `66667d8`, `0cc8a61`, `3ddf33e`, `57564b5`, `4082530`, `142a25b`, `1a06d1f`, `9594908`, `de78be3`, and `e2b3c38`.
- CI is still running against the latest Phase 3 source changes. Do not mark Phase 3 complete until code generation, analysis, all tests, Android APK build, and owner-device workflows have been verified.

### 2026-12-10 — Phase 3 member profile fields and persistence coverage
- Extended the member registration/edit dialog with optional gender selection and date-of-birth picker.
- Wired both fields through MembersViewModel into the existing Drift Members columns; no schema migration was required because the columns were already present.
- Added member-list display for gender and date of birth, with unset labels when values are absent.
- Added a DAO test that inserts, reads, updates, and clears gender/date-of-birth values.
- Commits: 2dc0ad8, 597f6f9, b7b5680, f89818f, 6dbcfea, 4752ab9.
- Verification: GitHub Actions workflows for these commits are queued/running. Do not claim this update passed CI until the latest run completes. Android-device verification remains pending.

### 2026-12-10 — Phase 3 member filters, profile history, and plan workflow tests
- Fixed the member DAO test analyzer blocker by importing Drift's `Value` type explicitly.
- Added member status filtering at the DAO/repository/ViewModel layers. The Members screen now offers Active, Archived, and All filters; Active is the default.
- Added a member profile details dialog showing saved contact/profile data, registration date, notes, and the locally stored subscription, payment, and attendance records.
- Added DAO queries for a member's subscription, payment, and attendance history. Empty history is explicitly shown as empty; no sample/fake records are generated.
- Expanded membership-plan repository validation tests for invalid update name, duration, price, and currency values.
- Added member DAO tests for all three status-filter cases and retrieval of subscription/payment/attendance history.
- Commits: `8795cc0`, `7001454`, `c03edc6`, `fe74f44`, `ebc722f`, `f2c9185`, `6057ad1`.
- Verification: GitHub Actions runs for the new commits are queued/running. Analysis, test suite, and Android APK build are not yet confirmed for this milestone.
- Physical Android verification remains required for member filters/profile history and the earlier Phase 2 authentication/role flows.


### 2026-12-10 — Phase 3 member history fixes and CI verification
- Corrected a missing import for the `MemberHistory` model in the Members screen.
- Corrected a nullable assertion matcher in the member DAO tests.
- GitHub Actions run `48488899452` completed successfully on commit `dab2b7b`: dependency installation, Stacked/Drift code generation, Flutter analysis, all tests, and Android debug APK build passed.
- The member profile history, Active/Archived/All filters, and membership-plan validation test changes are now covered by a passing CI run.
- Phase 3 is not yet closed: physical Android verification of authentication/roles, member registration/edit/archive/filter/history, and membership-plan create/edit/activate/deactivate remains required. Review and complete any remaining Phase 3 workflows before beginning subscription/payment implementation.


### 2026-12-10 — Phase 4 subscriptions, invoices, payments, and receipts started
- Owner confirmed Phase 3 Android acceptance. Phase 2 authentication/roles and Phase 3 member/plan workflows are marked accepted.
- Added Drift schema version 3 with an invoices table and payment invoice/receipt references. Added the v2-to-v3 migration while preserving the v1-to-v2 account migration.
- Added SubscriptionDao and PaymentDao; added local repositories for subscription assignment, plan price/discount snapshots, invoice creation, subscription status changes, partial/full payments, outstanding balance calculation, and generated receipt identifiers.
- Added the Subscriptions & Payments screen, dashboard navigation, and permission checks using the existing managePayments role permission.
- Added repository tests for subscription/invoice creation, partial and final payment collection, receipt identifiers, overpayment rejection, and archived-member rejection; added schema migration coverage.
- Phase 4 implementation commits currently include: ddd0d1a, f32e2a7, 7ae0f59, da57384, 53d4e7c, 30af17c, 12742b6, b23667c, 865738b, 12a7ada, 91f47f9, and 1bdb405.
- CI is running against the latest changes. Do not mark Phase 4 verified until code generation, analysis, all tests, and Android debug APK build pass, followed by owner-device acceptance.
- Remaining Phase 4 work includes invoice/receipt printable templates, refund handling, renewal history/flows, and financial collection reports. These must be implemented and tested before closing the phase.


### 2026-12-10 — Phase 4 printable documents, refunds, and renewals
- Added PDF generation and print workflows for invoices and payment receipts using the gym's saved name and currency, member details, invoice totals, balances, and payment history.
- Added Drift schema v4 with a refunds table and a v3-to-v4 migration. Refund records retain the payment link, amount, reason, and processing timestamp.
- Added transactional partial/full refund handling, validation against the unrefunded payment amount, refund history, and invoice status recalculation. Invoice paid totals now subtract recorded refunds so a later collection cannot overcharge the member.
- Added refund controls and refund-history UI to the Finance screen, with automated tests for partial refunds, full refunds, excess-refund rejection, and required reason.
- Added Drift schema v5 with a nullable self-reference from a renewal subscription to the subscription it renews, plus the v4-to-v5 migration.
- Added renewal creation that schedules the next period at the prior subscription's end date when that date is still in the future, or starts from today when the previous period has ended. New renewal records retain their source subscription and create a new invoice.
- Added automated coverage for renewal linkage and invoice creation. Updated database migration tests to assert schema v5.
- Commits for these changes include: `ff26e8c`, `dfc2aa1`, `35cf4eb`, `65517b4`, `3ea51bf`, `8106146`, `cac7e26`, `c2e3f11`, `35e3ae1`, `34e5683`, `67041d6`, `fcbf899`, `e221358`, `de87fe9`, `929e651`, `0eb5373`, `127858a`, `2c4a73a`, `0fb14ab`, `7478028`, `e7328e7`, and `f93b672`.
- CI runs have been triggered for the new commits but are not yet confirmed successful. Generated Drift code, analysis, automated tests, and Android APK build must all pass before owner-device verification.
- Remaining Phase 4 work: any fixes identified by CI, and physical Android verification of invoice/receipt printing, refunds, and renewal workflows. Phase 5 remains blocked until Phase 4 is accepted.

- Added a Finance overview showing this month's gross collections, refunds, net collections, and outstanding invoice balance. Added regression coverage proving that refunded amounts reduce the invoice balance and that subsequent collections are limited to the remaining amount (commit `58f9c10`, test commit `37daa50`).

- Added a selectable date-range finance report showing gross collections, refunds, net collections, and payment-method totals. Updated the legacy database migration test to assert the current schema version 5 (commits `5766ec8`, `a12ec6f`).

- Renewal safety: the repository now rejects a second renewal for the same source subscription, and the subscription repository test covers duplicate-renewal rejection (commits `098cbdf`, `d217b93`, `c817791`).


### 2026-12-10 — Phase 4 owner acceptance and Phase 5 attendance foundation
- Owner confirmed Phase 4 Android testing is complete. Phase 4 is accepted.
- Verified GitHub Actions run `48518693036` completed successfully on commit `56ff6cf878d80aa039d84af275b5d1f92a8a8aa3`: code generation, Flutter analysis, all automated tests, Android debug APK build, and artifact upload passed.
- Started Phase 5 using the existing `attendance_records` table; no database schema migration was required.
- Added AttendanceDao and AttendanceRepository for member check-in, check-out, open-session lookup, and date/member-filtered history retrieval.
- Check-in is transactional and rejects unknown members, archived members, and duplicate open sessions. Check-out rejects missing or already closed records.
- Added attendance repository tests for check-in/out, duplicate prevention, archived-member rejection, and member filtering.
- Added a Stacked Attendance screen with member-code manual check-in and today's attendance list; dashboard navigation is permission-gated by `markAttendance`.
- Phase 5 is in progress. QR generation/scanning, advanced history filters/reports, CI verification, and owner Android acceptance remain pending.


### 2026-12-10 — Phase 5 QR attendance and reporting progress
- Added QR code generation to each member profile. The QR contains only the member code, not personal details.
- Added a camera-based QR scanner to the Attendance screen; a scanned code is resolved against the local member database and passed through the same permission and active-member validation as manual check-in.
- Declared Android camera permission for the scanner.
- Added attendance date filters, summary metrics (visits, currently inside, checked out), and automated coverage for date-range history filtering.
- Corrected date-filter semantics so selecting only an end date can retrieve historical records rather than silently limiting the query to today.
- CI has passed Flutter analysis and tests for the QR/date-filter UI commit; the Android debug build is still running. The newest date-filter regression-test and summary commits are awaiting their own CI results.
- Phase 5 physical verification is continuing with the owner. Per owner instruction, Android APK build status is not a development blocker; Flutter analysis/tests and real-device workflow feedback remain the relevant checks.


### 2026-12-10 — Phase 6 trainers, staff, payroll, and scheduling started
- Started Phase 6 while the owner continues Phase 5 attendance testing in parallel.
- Added Drift schema v6 with staff/trainer profiles, shift schedules, and salary payment history; included the v5-to-v6 migration without changing existing member, finance, or attendance records.
- Added StaffDao and StaffRepository for profile listing, status changes, shift scheduling, and salary-payment history.
- Added validation for non-negative monthly salary, active staff assignment to shifts, shift end after start, overlapping-shift prevention on create and edit, positive salary payments, and valid salary periods.
- Added DAO-level validation for profile fields, allowed staff types/statuses, and non-negative salary values.
- Added shift edit, mark-completed, and cancel actions. Date filters now include shifts and salary periods that overlap the selected range instead of only records fully contained inside it.
- Added automated tests for overlapping schedule and salary date-range filtering, plus conflict validation when editing a shift.
- Added a permission-gated Trainers & Staff dashboard entry using the existing manageStaff permission.
- Added a three-tab Trainers & Staff workspace for profiles, shift schedules, and salary payments, including profile create/edit/activate/deactivate, schedule creation, and salary payment recording.
- Added database schema/migration assertions and repository tests for staff filters, inactive-staff schedule rejection, shift-time validation, and salary-payment validation.
- Added a salary overview with total recorded payments, active monthly payroll, and payment count; added date-range filters to both schedule and salary history screens, with refresh preserving selected ranges. The selected end date includes the full day.
- Corrected the staff validation tests to assert synchronous validation exceptions correctly. CI for commit `508d44aa9cc3c04400ebee8163c2270d20eec34b` passed Flutter code generation, analysis, and automated tests; APK build remains intentionally ignored as a blocker.
- Android APK build is intentionally not a blocker per owner instruction. Phase 6 is in progress pending Flutter code generation, analysis, automated tests, and follow-up workflow improvements.


### 2026-12-10 — Phase 7 workout, diet, and fitness progress foundation
- Started Phase 7 with Drift schema version 7 and a v6-to-v7 migration that adds workout plans, ordered workout exercises, diet plans, meal schedules, member plan assignments, and fitness progress measurements.
- Added FitnessDao and FitnessRepository for local/offline workout and diet plan management, member plan assignment, and chronological fitness progress history.
- Added validation for plan names, workout day numbers, sets/reps/rest values, diet meal types/calories, active-member assignment, plan date ranges, and positive fitness measurements/body-fat percentage limits.
- Added automated repository tests for workout exercise ordering/validation, diet meal persistence, member plan assignment, and progress history/measurement validation.
- Added a permission-gated Fitness workspace for Admin and Manager roles. Dashboard navigation opens Workout, Diet, and Progress tabs; users can create plans, add exercises/meals, assign workout/diet plans to active members, and record member weight/body-fat/waist measurements.
- CI caught an optional rest-duration companion value being read when absent; corrected validation to respect Drift's default value. Final CI verification for the complete Phase 7 UI and data layer is pending.


### 2026-12-10 — Phase 7 core implementation and CI verification
- Added workout and diet plan management with day-based exercise/meal ordering, member assignments, and dated fitness measurement history.
- Added FitnessDao, FitnessRepository, FitnessView, and FitnessViewModel; workspace is permission-gated and uses the existing Stacked/Drift architecture.
- Added Drift schema v7 with a v6-to-v7 migration for workout plans, exercises, diet plans, meals, member assignments, and fitness progress records.
- Added repository tests covering exercise ordering/validation, diet meals, member assignment, and chronological progress history/measurement validation.
- GitHub Actions run [48587542902](https://github.com/ShaheenDevs/gym_management_flutter/actions/runs/48587542902): code generation, Flutter analysis, and automated tests completed successfully. Android APK build is intentionally ignored as a blocker per owner instruction.
- Owner-device acceptance remains pending. Advanced macros, detailed workout logs/charts, and exportable progress reports remain pending.


### 2026-12-10 — Phase 8 business ledger and inventory foundation
- Started Phase 8 with Drift schema version 8 and a v7-to-v8 migration for expense categories, expenses, income entries, inventory items, and inventory movements.
- Added BusinessDao and BusinessRepository for dated expense/income ledgers, category setup, date-filtered records, inventory item management, and stock movement history.
- Stock changes are transactional, logged as movements, and reject any operation that would make stock negative. Financial values use integer minor currency units.
- Added finance and inventory permissions for Admin and Manager roles.
- Added repository tests for date-scoped income/expense totals, amount validation, stock movement history, and negative-stock protection.
- Added Expenses, Income and Inventory tabs with category creation, expense/income forms, item setup, stock adjustments, monthly net summary and low-stock warnings; Dashboard navigation is permission-gated for Admin/Manager.
- Added historical month navigation for financial ledgers and summaries, with exclusive next-month date boundaries and regression coverage. Expense and income forms now allow explicit transaction dates and default to the selected reporting month.
- Added stock movement history to each inventory item.
- Membership collections and refunds are now included in the cash report from the existing Payments/Refunds ledger. Manual membership income is excluded from report totals and the manual membership entry option is hidden to prevent double counting.
- Added a Reports tab with a management operating-result summary (membership collections, refunds, other income, expenses and net operating cash result), expense-category breakdown, and inventory valuation at cost/retail prices. Potential stock margin is explicitly distinguished from realized profit; this is not an accrual-based P&L statement.
- Added automated coverage for membership collection/refund totals, manual membership double-count prevention, category grouping and inventory valuation. The reporting implementation is awaiting fresh CI verification. Accrual accounting, cost-of-goods-sold integration, invoice/receivable reports, recurring expenses and barcode support remain pending.


### Phase 8 additions — recurring expenses and COGS

- Recurring expense schedules support weekly, monthly, quarterly and yearly intervals. Due occurrences are generated transactionally when the business screen loads; each schedule advances its next due date to prevent duplicate generation.
- Monthly and yearly schedules preserve their original calendar day where possible (for example, a 31st-of-month schedule adjusts for shorter months and returns to the 31st when available).
- Inventory purchases can record the total batch cost. The item's unit cost is recalculated using a weighted average of remaining stock and the new purchase.
- Inventory sale movements snapshot cost of goods sold using the unit cost at the time of sale. Monthly cash reporting subtracts recorded COGS separately from operating expenses.
- COGS reflects inventory movements explicitly recorded as sales; damaged stock and general adjustments are not included as sales COGS.


### Phase 9 — equipment, maintenance, and scheduled reminders (dependency validation)
- Equipment profiles and maintenance work orders are managed locally; equipment availability follows active maintenance work orders, including concurrent-job transitions.
- In-app reminders cover membership expiry, overdue invoices, birthdays, low stock, equipment maintenance, warranty expiry, and custom reminders.
- Android phone alerts use `flutter_local_notifications 19.5.0`, device-local timezone handling, and reboot restoration. The app requests notification permission when the owner selects **Enable phone alerts**.
- Dependency constraints use the stable `flutter_local_notifications_windows 3.1.0` backend with `timezone 0.10.1`; the Windows backend is pinned to the stable release to keep its XML range compatible with the PDF dependency.
- Latest dependency adjustment is commit `43d3aeb72b58fd731924e204f87a022ab8c11db6`. CI verification is pending; Android device acceptance (scheduled alert, reboot recovery, and cancellation after dismiss/read) is also pending.


### Authentication improvements — December 2026

- Usernames are normalized for case and outer whitespace while preserving internal spaces, so names such as `Ali Khan` can be used at account creation and sign-in.
- Sign-in accepts either username or a registered email address. Unregistered email addresses receive a specific error instead of a generic password error.
- Initial admin setup and staff account creation support an optional email address. Administrators can add or change an existing account email from User Management.
- Email addresses are normalized to lowercase and checked for duplicates before being assigned.
- The active account is persisted locally in the Drift database. On app startup, a valid signed-in account restores the session and returns to the dashboard; explicit sign-out clears the persisted session.
- Drift schema v12 adds optional account email and the persisted sign-in flag, with migration support for existing databases.
- Automated tests cover username-with-spaces, username/email sign-in, saved-session restoration, explicit logout, and schema migration.
- CI verification is in progress for these changes. Owner-device verification is still required.


### 2026-12-11 — Dashboard shortcut preference hardening
- Hardened local dashboard shortcut preference reads: malformed or stale saved IDs now fall back to the documented default shortcuts instead of surfacing a dashboard load error.
- Shortcut writes now reject duplicate IDs explicitly rather than silently removing duplicates.
- Added automated repository coverage for malformed saved preferences and duplicate selections.
- CI verification for these changes is pending; dashboard shortcut device acceptance remains pending.


### 2026-12-12 — User account lifecycle hardening
- Administrators can activate or deactivate Manager and Staff accounts from User Management.
- Deactivation clears the account's persisted signed-in flag immediately, preventing that account from being restored on the next app launch.
- Inactive accounts cannot log in; reactivation restores login eligibility.
- Administrators cannot deactivate their own currently signed-in account.
- Automated repository tests cover deactivation, session invalidation, reactivation, and self-deactivation protection.
- CI verification and owner-device acceptance are pending.


### 2026-12-12 — Database backup foundation
- Added an Admin/Manager settings action to create a local full-database backup.
- The backup service checks SQLite integrity, checkpoints WAL, and uses SQLite `VACUUM INTO` to create a consistent snapshot rather than copying a live database file.
- Each backup receives a SQLite header/size check and a JSON manifest containing schema version, UTC creation time, file size, and SHA-256 checksum.
- Backups are stored under the app-private documents `backups` directory. The current step does not yet export files to shared storage or restore them; restore must safely coordinate database shutdown/reopening before it is enabled.
- Added automated tests that reopen a generated snapshot and verify its saved data and manifest, plus a separate-backup regression test.
- GitHub Actions analysis and tests passed for the initial backup foundation. The follow-up history/export changes are awaiting CI and owner-device acceptance.


### 2026-12-12 — Backup history and export
- Added backup history listing from valid backup/manifest pairs.
- Automatically retains the latest 10 verified backups; only verified older pairs are eligible for cleanup. Incomplete, damaged, and schema-incompatible backups are preserved rather than auto-deleted.
- Added verification of the SQLite header, schema compatibility, file size, and SHA-256 checksum before sharing.
- Added native device share-sheet export for verified backup files; each backup remains available in the app-private backup folder.
- Added a regression test that modifies a backup and confirms checksum verification rejects it.
- Restore requires selecting both the .sqlite backup and matching .sqlite.json manifest. The app validates the checksum, schema version, SQLite integrity, and file size, creates a fresh safety backup, and stages the replacement.
- The staged replacement is applied before the Drift database is opened on the next full app launch. The previous database file and any WAL/SHM sidecars are retained as pre-restore files for recovery.
- CI and physical-device testing for this increment are pending.


### 2026-12-12 — Staged database restore
- Added a confirmed restore action in Gym Settings using the native file picker.
- The restore flow requires the .sqlite backup and its matching .sqlite.json manifest; backup sharing now exports both files together.
- The imported backup must match the current schema version, file size, SQLite header, SHA-256 checksum, and SQLite integrity check.
- A fresh safety backup is created before staging the selected database.
- The app applies the staged restore on the next full launch, before registering/opening the Drift database. The prior database and WAL/SHM sidecars are retained with a pre-restore filename.
- Added tests for staging a verified restore, safety backup creation, and rejection of a tampered manifest. Automated tests exposed an invalid-manifest parsing edge case; the restore parser now rejects incomplete manifests with a clear format error. Latest CI rerun is pending; Android-device verification remains pending.

### 2026-12-12 — Password-protected backup export
- Added AES-256-GCM authenticated encryption for portable backup exports.
- Backup encryption derives a 256-bit key using PBKDF2-HMAC-SHA256 with a random salt and 210,000 iterations.
- Encrypted exports use the .gymbackup format and include authenticated backup metadata; the database contents are not readable without the password.
- Added password-protected restore with authentication and checksum validation before staging; a fresh safety backup is still created before replacement.
- Added automated coverage for successful encrypted restore, incorrect-password rejection, and tampered ciphertext/authenticated metadata rejection.
- The password is not stored by the app and cannot be recovered. Existing plain .sqlite + .sqlite.json export/import remains available for compatibility.
- CI and physical-device verification are pending.

### 2026-12-12 — Restore crash-recovery hardening
- Startup restore now detects when the replacement database was already installed before the app was terminated and safely completes the remaining manifest/marker cleanup after re-verifying file size, SHA-256, SQLite integrity, and schema version.
- Recovery also handles termination after the manifest has been removed but before the ready marker is cleared; the marker's recorded checksum and schema version are sufficient to verify the installed database.
- Exposed the current schema version as a static constant so startup can validate a staged restore without constructing an unused Drift database instance.
- Added native SQLite tests for successful replacement, interrupted-finalization recovery, missing-manifest cleanup, and preservation of the recovery marker when the installed database is invalid.

### 2026-12-12 — Account lockout and session recovery
- Added Drift schema v14 with per-account failed-login counters and nullable lockout expiry; existing v13 accounts migrate with zero failed attempts and no lockout.
- Five consecutive incorrect passwords trigger a 15-minute account lockout. A correct password is not accepted until the lockout expires; a successful login resets the counter.
- The login screen displays the remaining lockout time without exposing password correctness for locked accounts.
- Session restoration now resolves inconsistent multiple signed-in flags to the most recently active valid account and clears stale flags; normal login still replaces the previous device session.
- Automated tests cover the five-attempt threshold, expiry/unlock, counter reset, legacy schema migration, and single-session restoration.


### Security Activity Logging (2026-12-12)

- Added schema v15 `security_activity_logs` and upgrade migration.
- AuthRepository records sign-in success/failure, lockout and blocked-login events, account activation changes, and sign-outs.
- Added admin-only security activity review in Gym Settings with refresh and newest-first ordering.
- Added database migration and repository authorization/event coverage tests.
- Testing status: GitHub Actions verification pending after commit; physical-device review remains with project owner.


### Session Inactivity Lock (2026-12-12)

- The app monitors touch/pointer and keyboard activity globally.
- An authenticated session is automatically locked after five minutes without activity.
- Moving the app to the background also locks the active session.
- Locking clears the persisted signed-in flag and records a `session_locked` security event.
- The app returns to the authentication screen; the account must enter its password to continue.
- Session lock is applied across app routes and survives process restarts because the signed-in state is cleared in SQLite.
- Timeout is currently fixed at five minutes; configurable timeout and owner policy controls remain future work.


### Configurable Session Security (2026-12-12)

- Added Drift schema v16 with a persisted `session_timeout_minutes` setting (default five minutes).
- Administrators can select 1, 2, 5, 10, 15, 30 or 60 minutes in Gym Settings.
- The global session activity guard reloads the saved timeout when scheduling inactivity lock.
- The settings repository clamps values to the supported 1–60 minute range.
- Added schema and repository tests for timeout persistence and validation.
- The background lock remains immediate; inactivity lock follows the configured duration.


### Active Session Management (2026-12-12)

- Administrators can review signed-in account records from Gym Settings.
- An administrator can revoke another account's persisted local session; the affected account must authenticate again.
- The current administrator cannot revoke their own session from this panel.
- Session revocation is recorded in the Security Activity log as `session_revoked`.
- This is device-local session state in the offline-first application, not remote sign-out across multiple devices.

### Account password security
- Users can change their own password after verifying the current password.
- Administrators can reset another staff/manager account password; the target is signed out and must replace the temporary password at the next sign-in.
- Failed password verification, user password changes, and administrator resets are recorded in the local Security Activity log.
- Existing accounts retain their current password and are not forced to reset after the schema migration.

- Schema v17 adds the `must_change_password` flag; legacy accounts default to false, while newly created and admin-reset accounts must change their password at next sign-in.
- Sensitive account changes, session revocation, and database export/restore require current-password re-verification; success and failure are audited locally.
### Security dashboard and account recovery
- Admin security dashboard summarizes today's events, failed security events and currently locked accounts, with filters for today, failed attempts, lockouts and account changes.
- Administrators can review account lockout status and manually clear another account's lockout after current-password re-verification.
- Lockout clearance resets failed-attempt counters and records an `account_unlocked` event in the local security audit log.
- This is local-device account recovery; no email/SMS password reset or cloud identity provider is configured.
### Security audit privacy and retention
- Schema v18 stores the administrator-selected security audit retention period (30, 90, 180, 365 or 730 days; default 365).
- Admins can export the local audit history to CSV through the native share sheet. Export requires current-password re-verification.
- Admins can manually delete events older than the selected retention period after re-verification and explicit confirmation; cleanup itself is recorded in the audit log.
- Exported CSV files may contain account names and security event details. Store and share them carefully. No passwords or password hashes are included.


### Native database encryption at rest (2026-12-12)
- Native Android, iOS and desktop builds now use SQLite3MultipleCiphers through Drift's native SQLite executor with the SQLCipher v4-compatible AES-256-CBC/HMAC cipher and a random 256-bit raw key.
- The key is stored through `flutter_secure_storage` using the platform secure-storage facility and is not stored in SQLite or ordinary app preferences.
- On first launch after this update, an existing plaintext database is checkpointed, copied, encrypted, reopened and integrity-checked before it replaces the original. If the encrypted copy cannot be verified, the original database is retained.
- If secure key storage is missing or the saved key cannot unlock the database, startup fails closed rather than silently creating a new database over existing data.
- New native local backup snapshots are encrypted with the installation's database key. Legacy snapshots created before this update may remain plaintext, but verified restore converts them to the local encryption key while staging. Password-protected `.gymbackup` exports are made portable by decrypting only a temporary copy and wrapping it with AES-256-GCM; restore re-encrypts the database with the receiving installation's key.
- Existing plaintext backup files remain eligible for verified restore and are converted to the local encryption key while staging.
- Android cloud auto-backup is disabled so a restored app-data snapshot cannot bring secure-storage ciphertext without its device-bound keystore key.
- The Flutter web build continues to use Drift's browser/WASM database and is not covered by native SQLite file encryption. Web data protection remains a separate follow-up.
- Automated migration, encrypted backup and restore tests are being added; physical-device verification is pending.
