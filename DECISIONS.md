# PawTrack — Design Decisions

## Architecture
PawTrack is designed as a local-first app with a clear separation between persistence, sync, and UI layers.

The app uses SwiftUI with SwiftData as the local source of truth. Views read visits directly from SwiftData using `@Query`, keeping the UI in sync with local changes without maintaining a mirrored view-model collection.

Network-style importing is isolated behind `NetworkClient` and `DataLoader`. `NetworkClient` represents the hypothetical remote API, while `MockNetworkClient` currently reads bundled JSON and simulates latency. `DataLoader` is injected via the SwiftUI environment so views can trigger reloads and observe loading and error state without owning fetch logic.

I intentionally kept pull-to-refresh and startup import as explicit reload operations instead of polling. In a production app, background refresh, push notifications, or content-available notifications could call the same loader entry point.

Trade-off: `DataLoader` currently owns a separate `ModelContext` and saves once after a full sync, which keeps UI updates coalesced for this scale. For larger imports or heavier background work, I would move this to a dedicated SwiftData `ModelActor` so imports run off the main actor while preserving the single-save behavior.

## Data Modeling
`Visit` is a SwiftData `@Model` and also conforms to `Codable` so mock network responses can deserialize directly into the persisted model. The JSON has a nested `scheduledWindow`, but the persisted model stores that as optional `scheduledStart` and `scheduledEnd` dates. This keeps SwiftData predicates simple and prevents the JSON shape from dictating the persistence model.

Photos are modeled as separate SwiftData `Photo` models related to `Visit` with cascade delete. Photo bytes use `@Attribute(.externalStorage)`, which lets SwiftData manage large binary data outside the main row storage.

Location is stored on `Visit` as optional latitude/longitude. The detail view lazily asks the model to geocode its address only when the map is displayed and coordinates are missing. If a fetched update changes the address, the stored coordinates are cleared so the next detail view load can geocode the new address.

## Data Quality
Some visits can have `scheduledWindow: null`. These decode successfully but are excluded from today's visit list because there is no reliable schedule date to query.

The fixture dates are static, so `MockNetworkClient` shifts them relative to the current day. It finds the oldest timestamp in the JSON, treats that day as "today," and shifts all other timestamps by the same offset. This keeps the sample useful without hard-coding new dates.

The JSON includes photo filename strings, but not fetchable image URLs or bundled image assets. I do not import those strings as real photos because there is no data to display. Captured or selected photos are persisted locally instead.

## State Management
Visit status transitions are sequential and live on the `Visit` model through `advanceStatus(at:)`:

- `upcoming` -> `en_route`
- `en_route` -> `in_progress`
- `in_progress` -> `completed`

Each transition records the matching timestamp (`enRouteAt`, `startedAt`, `completedAt`). Completed and cancelled visits do not expose further transitions.

The detail view renders these states as a timeline rather than independent buttons. The current status is the only emphasized item in the timeline. Upcoming visits can show urgency based on the scheduled window: yellow when the visit is starting soon or currently within its scheduled window, and red when overdue. Cancelled visits hide the timeline unless there is movement history, such as an `enRouteAt` or `startedAt` timestamp, worth documenting.

State changes are wrapped in a small SwiftUI animation so the timeline updates subtly when the sitter advances a visit.

## Photo Storage
Captured and selected photos are converted to JPEG data and stored as related SwiftData `Photo` objects using external storage. This keeps photos associated with the visit, survives relaunch, and allows deletes to cascade.

The detail view displays photos in a square cropped grid similar to the iOS Photos app. Camera permission denial is handled by showing an alert that directs the sitter to Settings. The current picker implementation still uses `UIImagePickerController` for camera/library access because it gives one path for both sources; a future version could switch library selection to SwiftUI `PhotosPicker` while keeping camera capture on UIKit.

`ImageLoader` was updated to use a `URLCache`-backed `URLSession` for remote image loading. That is primarily future-facing because the current fixture data does not provide real image URLs.

## Starter Code
The starter project was extended to support local persistence, network-style loading, richer visit detail UI, and photo capture:

- Added SwiftData persistence for `Visit` and `Photo`.
- Added `DataLoader` as the import/sync boundary.
- Added `NetworkClient` abstraction with a mock JSON-backed implementation.
- Updated visit list querying to use a SwiftData predicate for today's scheduled visits instead of fetching everything.
- Expanded visit detail with status timeline, photo capture/library import, lazy geocoding, and a SwiftUI map.
- Updated image loading to use `URLCache`.

## What I'd Do With More Time
### Architecture & Data Layer
- Move import and sync into a dedicated SwiftData `ModelActor`.
  Ensures thread safety and keeps heavy work off the main actor.
- Introduce conflict resolution for server sync.
  Handle concurrent edits and define clear source-of-truth rules.
- Further separate networking, persistence, and domain logic.
  Move toward a clearer data flow boundary, such as a repository pattern.

### Sync & Backend Integration
- Integrate a real backend for visits and photos.
  Upload images instead of storing them locally only.
- Support incremental sync.
  Avoid full reloads and improve efficiency.
- Add background sync.
  Keep data fresh and handle retry logic gracefully.

### Performance & Scalability
- Optimize large dataset handling.
  Add pagination or incremental loading.
- Improve image loading and caching.
  Add thumbnail generation and avoid loading full-resolution images unnecessarily.

### UX & Product Improvements
- Add a home screen widget and Live Activity with “time to leave” notifications.
  Include ETA based on the user’s current location and quick access to navigation.
- Add navigation support.
  Open visits in Apple Maps or the user’s preferred mapping app for directions.
- Expand scheduling beyond a single day.
  Add multi-day views and a calendar-style interface.
- Introduce job management flows.
  Allow users to accept or reject incoming visits.
- Add earnings overview.
  Provide a summary of completed and estimated earnings for the week or month.
- Enhance visit communication.
  Allow sitters to leave notes for owners alongside photos.
- Support richer media.
  Add video capture and sharing with the owner.
- Surface key visit information.
  Make access details (e.g., door codes) easily visible and accessible.
- Extend to additional platforms.
  Add an Apple Watch app for quick actions and status updates.
- Add in-car experience.
  Provide CarPlay support with next appointment, navigation, and quick call actions.
- Track mileage.
  Support mileage tracking with export for tax purposes.

### Testing & Reliability
- Add unit tests for visit status transitions, data normalization logic, and `DataLoader` behavior.
- Add UI tests for visit list and detail flows, including status transitions.

### Observability & Debugging
- Add structured logging for network requests, sync operations, and data import.
- Add lightweight analytics hooks for key flows and failures.
