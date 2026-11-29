# Admin dashboard implementation notes

## Increment 4: Role-based admin portals (Bus Admin vs EV Admin)

The admin portal distinguishes roles stored in Firestore and automatically routes authenticated administrators to their specialized operations dashboards:

### 1. Supported Roles & Storage

Admin records are verified in the `admins` collection (with fallback to `users`):

| Role ID | Enum | Display Title | Scope & Purpose |
| --- | --- | --- | --- |
| `bus_admin` (or `busadmin`, `bus`) | `AdminRole.busAdmin` | Bus Administrator | Dedicated dashboard for bus fleet, daily timetables (w.e.f. 27-07-2026), and student ticket bookings |
| `ev_admin` (or `evadmin`, `ev`, `cart_admin`) | `AdminRole.evAdmin` | EV Cart Administrator | Dedicated dashboard for electric golf carts, live battery/location beacons, and on-demand student ride requests |
| `admin` (or `super_admin`) | `AdminRole.superAdmin` | Transit System Administrator | Unified system dashboard with quick access and switcher to both Bus and EV dashboards |

### 2. Specialized Dashboards

- **Bus Admin Dashboard (`BusAdminDashboardScreen`):**
  - **Metrics:** Active Buses, Registered Bus Fleet, Today's Scheduled Trips (dynamic weekday timetable), Bus Tickets Issued.
  - **Panels:** Active Bus Fleet records list, Recent Bus Ticket bookings stream.
  - **Modules:** Bus Schedules & Timetable Manager, Bus Fleet Management, Bus Tickets & Passes, Student Transit Directory.

- **EV Admin Dashboard (`EvAdminDashboardScreen`):**
  - **Metrics:** Active Ride Requests, EV Carts Tracked, Completed Rides, Online Drivers on Duty.
  - **Panels:** Live on-demand Ride Requests stream, EV Cart Fleet Status & Battery percentage beacons.
  - **Modules:** EV Cart Locations & Fleet, Rides & Bookings Dispatch, Student Directory.

- **System Admin Dashboard (`AdminDashboardScreen`):**
  - Unified system overview reporting cross-transit metrics with top-bar and sidebar quick links to jump directly into the Bus Admin or EV Admin portals.

### 3. Login Flow & Development Preview

- `AdminAuthService` authenticates the administrator via email/password or Google, verifies their active status and admin role in Firestore, and returns an `AdminProfile`.
- `AdminLoginScreen` evaluates `profile.role` and executes an immediate push to the appropriate dashboard.
- Includes quick development role preview chips on `AdminLoginScreen` for testing role-specific layouts without manual Firebase user updates.

---

## Increment 1: Responsive overview and metrics

The dashboard follows the supplied `sarthi_admin_dashboard.html` reference for
its green SARTHI branding, left navigation, compact summary cards, and responsive
operations panels. Its sample numbers, simulated controls, decorative map, and
pretend fleet or activity entries were not carried over.

### Connected data

The dashboard reads the existing Firestore collections with aggregate counts
where possible. A failed or unauthorized count is displayed as unavailable.

| Dashboard label | Source | Meaning |
| --- | --- | --- |
| Student accounts | `users`, filtered by `role == student` | Registered student profiles |
| Active bus records | `buses`, filtered by `isActive == true` | Bus documents marked active |
| Active ride requests | `rides`, statuses `pending`, `accepted`, `in_progress` | Matches the current `RideRequest.isActive` model |
| Location records | `locations` | Location documents only; this is not a verified fleet count |

Each metric uses a Firestore aggregate count. A failed or unauthorized count is
displayed as unavailable instead of zero.

## Increment 2: Bounded operations panels

Recent rides are limited to five documents ordered by `createdAt`. The location
panel is limited to five documents and shows their stored status and timestamp.
It does not claim that a timestamp or position is current GPS.

Both panels have loading, empty, and read-error states.

## Increment 3: Management availability and session behavior

### Navigation status

- **Students:** Opens the existing `StudentManagementScreen`.
- **EV Cart Fleet, Bus Schedules, Rides & Bookings, Drivers:** Clearly marked as
  unavailable until an admin management screen exists.

Logout continues through Firebase Authentication and returns to the app's `/`
home route. Admin authorization remains in `AdminAuthService`.

### Follow-up dependencies

- A dedicated fleet registry is needed before reporting total carts or fleet
  availability.
- Reliable location freshness needs a defined update interval and trusted
  location source.
- Ride status naming should be aligned between the current model and roadmap
  before more detailed activity or lifecycle reporting is added.
- Firestore rules must permit the authorized admin account to read each
  dashboard collection; this change does not modify security rules.
