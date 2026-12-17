# Project: Cash Machine Maintenance Reporting

## Overview
A Flutter mobile application for banks and institutions using Note Counting Machines (NCM) and Note Sorting Machines (NSM) to report machine faults, assign technicians, track repair statuses, and keep maintenance history.

## Tech Stack
- **Frontend:** Flutter (Dart)
- **Backend & Auth:** Firebase Authentication, Cloud Firestore
- **Storage & Notifications:** Firebase Storage (for fault photos), Firebase Cloud Messaging (Push Notifications)
- **Location:** Google Maps / Geolocator (optional machine location)

## User Roles & Core Features
1. **Client (Bank/Institution Staff):**
   - Register & Login
   - Report Machine Fault (select NCM or NSM, describe issue, upload photo, attach GPS location)
   - View Service Request Status (`Pending`, `In Progress`, `Completed`)
   - View Maintenance History per machine
2. **Admin / Company:**
   - Admin Dashboard to view incoming fault reports
   - Assign jobs to specific technicians
   - View full maintenance logs
3. **Technician:**
   - Technician Dashboard to view assigned tasks
   - Receive push notifications for new assignments
   - Update maintenance status (`Pending` -> `In Progress` -> `Completed`)

## Folder Structure Guidelines
Organize `lib/` cleanly by feature or layer:
- `lib/models/` (UserModel, FaultReportModel, MachineModel)
- `lib/services/` (auth_service.dart, firestore_service.dart, storage_service.dart, notification_service.dart)
- `lib/screens/auth/` (login_screen.dart, register_screen.dart)
- `lib/screens/client/` (client_home.dart, report_fault_screen.dart, request_detail_screen.dart)
- `lib/screens/technician/` (tech_dashboard.dart)
- `lib/screens/admin/` (admin_dashboard.dart)
- `lib/widgets/` (reusable UI components)

## Development Rules for Codex
- Write clean, modular, null-safe Dart code.
- Use Material 3 design principles.
- Handle loading states and errors gracefully (e.g., during image uploads or Firestore queries).
- Before implementing Firebase calls, ensure placeholder or structured service methods are ready to connect with `firebase_options.dart`.
