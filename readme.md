# CampusHub — Day 1 Scaffold

Offline-first academic companion: Library, Timetable, Navigation — powered by on-device Gemma.

```
campushub/
├── backend/     Node/Express sync server (tested — see below)
├── mobile/      Flutter app skeleton (3 tabs wired to backend + local storage)
└── docs/        Architecture notes
```

## Backend — already working, tested end-to-end

```bash
cd backend
npm install
npm start        # listens on :4000
curl http://localhost:4000/health
```

Endpoints live and tested:
- `POST/GET /course-spaces`, `POST /course-spaces/:id/files`, `POST /course-spaces/:id/notes`, `GET /course-spaces/:id/offline-manifest`
- `POST /timetables`, `GET /timetables/share/:code`, `POST /timetables/share/:code/adopt`, `POST /timetables/check-clashes`
- `POST /map/campuses`, `POST /map/campuses/:id/labels` (auto-locks at density threshold), `GET /map/campuses/:id/search`, `GET /map/campuses/:id/offline-manifest`

Data persists to `backend/data/db.json` (flat file — good enough for a hackathon; swap for real Postgres/Firebase only if the project continues past the weekend).

## Mobile — skeleton, needs `flutter pub get` + your own device/emulator

This sandbox can't run Flutter, so the code hasn't been build-tested — treat it as a clean starting point, not a guarantee. On your machine:

```bash
cd mobile
flutter pub get
flutter run
```


## Team split (suggested, from the pitch doc)
1. **AI integration** — `gemma_service.dart`, model bundling, vision OCR prompt tuning
2. **Library UI** — screens/library_screen.dart + detail view, file upload UI, pin-for-offline polish
3. **Timetable** — screens/timetable_screen.dart, clash UI, local notification scheduling
4. **Navigation** — screens/navigation_screen.dart, offline tile caching, pin-drop UI
5. **Backend + demo** — keep the server running/deployed for the team, own the pitch video + writeup
