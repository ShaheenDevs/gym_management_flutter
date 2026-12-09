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
- The new repository was confirmed to exist and be empty at project start.
- No application files, dependencies, or existing user implementation were present to preserve.
- This README is the initial project record. No application code has been implemented yet.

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

All features below are currently pending unless explicitly marked otherwise.

### Core Features and UI

- [ ] Dashboard: member totals, active/expired/expiring members, attendance, income, outstanding payments, expenses, profit, registrations, transactions, charts, and quick actions.
- [ ] Member management: profiles, photos, contacts, emergency contacts, medical/fitness notes, status, search/filter, history, and PDF export.
- [ ] Membership plans: unlimited plan definitions, fixed/custom durations, pricing, discounts, start/end dates, renewal, extension, pause/resume, cancellation, transfer, and history.
- [ ] Subscriptions: member-plan assignments, status lifecycle, expiration calculation, renewal history, and alerts.
- [ ] Payments: full/partial payments, installments, payment methods, balances, refunds, discounts, receipts, and collection reports.
- [ ] Attendance: manual/member-ID/QR check-in, check-out, duplicate prevention, history, filters, and reports.
- [ ] Trainers: profiles, specialization, schedules, assigned members, attendance, salary/commission, and payment history.
- [ ] Workout plans: exercise library, sets/reps/weights/duration/rest, weekly schedules, assignments, and progress history.
- [ ] Diet plans: meal schedules, food/nutrition details, calorie and macro targets, member assignments, and progress.
- [ ] Fitness progress: weight, body measurements, and historical progress reports.
- [ ] Staff: employee profiles, roles, attendance, salaries, advances, payments, and performance reports.
- [ ] Expenses: categories, common expense types, entries, history, and reports.
- [ ] Income and profit: membership, personal training, product sales, other income, expense totals, outstanding amounts, and profit/loss summaries.
- [ ] Inventory: products, categories, purchase/selling prices, stock adjustments, sales, low-stock alerts, and profitability.
- [ ] Equipment: purchase/warranty details, condition, availability, maintenance history, and maintenance costs.
- [ ] Notifications: offline local reminders for expirations, dues, birthdays, renewals, low stock, and custom reminders.
- [ ] Reports: member, membership, attendance, payment, income, expense, profit/loss, trainer, staff, inventory, and date-range reports.
- [ ] Documents: invoices, numbered receipts, PDF export, printing, and sharing.
- [ ] Gym settings: business details, logo, currency, date/time formats, receipt settings, theme, and notification preferences.
- [ ] Roles and security: admin, manager, receptionist, trainer, permissions, local PIN/password, session lock, and activity logs.
- [ ] Backup and restore: local full backup, validation, restore, history, scheduled backups, and optional encryption.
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

- [ ] Material 3 responsive UI and light/dark themes.
- [ ] Stacked View/ViewModel separation and service locator.
- [ ] Drift schema, DAOs, migrations, foreign keys, indexes, and transactions.
- [ ] Repository implementations and dependency registration.
- [ ] Local file storage abstraction.
- [ ] Input validation and consistent error/loading/empty/success states.
- [ ] Local notifications.
- [ ] PDF and Excel generation.
- [ ] QR generation and scanning.
- [ ] Role-based access and secure local session handling.
- [ ] Unit, widget, database, and integration tests.
- [ ] Offline acceptance testing.
- [ ] Performance, accessibility, and production build verification.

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
| 1 | Repository analysis, architecture, project setup, theme, navigation, database design | [~] Reference analysis and initial plan recorded; app setup/database pending |
| 2 | Dashboard, gym settings, local authentication, roles and permissions | [ ] Pending |
| 3 | Member management and membership plans | [ ] Pending |
| 4 | Subscriptions, payments, invoices, and receipts | [ ] Pending |
| 5 | Attendance and QR functionality | [ ] Pending |
| 6 | Trainers, staff, salaries, and scheduling | [ ] Pending |
| 7 | Workout plans, diet plans, and fitness progress | [ ] Pending |
| 8 | Expenses, income, profit calculations, and inventory | [ ] Pending |
| 9 | Equipment management and notifications | [ ] Pending |
| 10 | Reports, PDF generation, Excel export, and printing | [ ] Pending |
| 11 | Backup, restore, security, and premium features | [ ] Pending |
| 12 | Complete testing, performance optimization, bug fixing, and production release | [ ] Pending |

## Development Progress

| Feature / Milestone | Flutter | Database | Backend | Testing |
|---|---|---|---|---|
| Reference repository analysis | ☒ Inspected | N/A | ☒ Inspected | N/A |
| New app setup | ☐ | ☐ | N/A | ☐ |
| Local database | ☐ | ☐ | N/A | ☐ |
| Dashboard and settings | ☐ | ☐ | N/A | ☐ |
| Members and memberships | ☐ | ☐ | N/A | ☐ |
| Payments and attendance | ☐ | ☐ | N/A | ☐ |
| Remaining modules | ☐ | ☐ | N/A | ☐ |

## API Documentation

No backend APIs are required for the offline-first core. If optional online services are approved later, document each endpoint with method, path, authentication, parameters, request/response examples, and error responses.

## Installation and Setup

Setup instructions will be added after the Flutter scaffold and dependencies are committed. Expected prerequisites:
- Flutter SDK compatible with the selected project constraints.
- Dart SDK bundled with Flutter.
- Android SDK and an Android device/emulator.
- Code generation through the project's build_runner workflow for Stacked and Drift.

## Testing Strategy

- Unit-test business rules, date calculations, balances, permissions, and profit calculations.
- Test Drift DAOs, constraints, migrations, and transaction rollback.
- Widget-test forms, navigation, validation, and empty/error states.
- Integration-test member registration, subscription, payment, attendance, renewal, backup, and restore.
- Verify core workflows in airplane mode.
- Do not mark a feature complete until relevant tests pass; record tests that could not run and why.

## Known Issues and Decisions

- No app code exists in the new repository at the initial baseline.
- No backend repository was provided because backend functionality is not required for the core.
- Multiple branches and cloud synchronization are future extensions; conflict-resolution and business rules must be designed before implementation.
- Premium entitlement enforcement must never disable core offline data access.
- Final table definitions and retention rules require detailed schema design in Phase 1.

## Development History

### 2026-12-09 — Initial project analysis and plan
- Inspected the permanent Flutter reference repository's package configuration, entry point, app locator/router, and top-level lib organization.
- Inspected the permanent Node.js reference repository's package configuration, server entry point, routes, controllers, Sequelize model loader, user model, and migrations directory.
- Confirmed the new gym Flutter repository exists and is empty.
- Added this initial README as the project development record.
- Tests: not run; no Flutter source code or project scaffold exists yet.
- Remaining: Phase 1 app scaffold, theme/navigation foundation, Drift database design and setup.

## Git and Release Policy

- Use meaningful milestone commits and review the diff before each commit.
- Preserve existing work and avoid force pushes or history rewrites.
- Never commit secrets, credentials, generated local data, or personal gym/member information.
- Keep this README synchronized with actual implementation and test status.
