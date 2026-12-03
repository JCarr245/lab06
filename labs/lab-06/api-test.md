# Lab 06: Server-Side Weather API Test

This document records the verification of the server-side Open-Meteo proxy route (`/api/weather`) and its UI integration in HouseFlow.

## Implementation Overview

- **Server route:** [route.ts](../../jcarrasco2-systems/app/src/app/api/weather/route.ts) (`GET /api/weather`, `dynamic = "force-dynamic"`)
- **Upstream endpoint & validation:** [weather.ts](../../jcarrasco2-systems/app/src/lib/weather.ts)
  - Calls `https://api.open-meteo.com/v1/forecast?latitude=52.52&longitude=13.41&hourly=temperature_2m`
  - Extracts and returns only the fields HouseFlow uses (`currentTime`, `currentTempC`, `unit`, `todayMinC`, `todayMaxC`, `upcoming`, `outdoorTip`), stripping raw Open-Meteo metadata (`latitude`, `longitude`, `generationtime_ms`, `utc_offset_seconds`, `timezone`, `timezone_abbreviation`, `elevation`, and full 168-hour arrays).
- **UI display:** [WeatherCard.tsx](../../jcarrasco2-systems/app/src/components/WeatherCard.tsx) inside [TodayTab.tsx](../../jcarrasco2-systems/app/src/components/TodayTab.tsx) (**Outdoor & Trash Weather** card).

---

## 1. Live Server Route Check (`HTTP 200 OK`)

With the Next.js dev server running on `http://localhost:3000`:

```bash
curl -s -i "http://localhost:3000/api/weather"
```

**Observed response:**
- **Status:** `HTTP/1.1 200 OK`
- **Content-Type:** `application/json`
- **Body:**

```json
{
  "currentTime": "2026-12-03T18:00",
  "currentTempC": 4.2,
  "unit": "°C",
  "todayMinC": 1.9,
  "todayMaxC": 6.5,
  "upcoming": [
    { "time": "2026-12-03T19:00", "temperatureC": 3.1 },
    { "time": "2026-12-03T20:00", "temperatureC": 2.6 },
    { "time": "2026-12-03T21:00", "temperatureC": 2.3 }
  ],
  "outdoorTip": "Chilly outside — grab a jacket before heading out for trash or porch chores."
}
```

---

## 2. Failure Mode Verification (Automated Vitest Suite)

All three failure modes and the UI recovery flow are verified in [weather.test.tsx](../../jcarrasco2-systems/app/src/__tests__/weather.test.tsx) (`npm --prefix jcarrasco2-systems/app test` → **6 test files, 22 tests passed**):

| Failure Case | Simulation in Test | Route Status | JSON `code` | Message Shown to User |
|---|---|---|---|---|
| **API is down** | Mocked `fetch` rejects with `TypeError("connect ECONNREFUSED")` | `503` | `api_down` | `Weather service is currently unavailable. Please try again later.` |
| **Slow API (> 5s)** | Mocked `fetch` never resolves until `AbortSignal` fires at `WEATHER_TIMEOUT_MS` (`5000` ms) using fake timers | `504` | `timeout` | `Weather service timed out after 5 seconds. Please try again.` |
| **Unexpected response** | Mocked `fetch` returns HTTP `200` with malformed `hourly` payload (`{ unexpected: true, hourly: { time: ["bad"] } }`) | `502` | `unexpected_response` | `Weather service returned unexpected data. Please try again later.` |

- **UI recovery test:** Verified `WeatherCard` renders the error alert when `/api/weather` returns `504`, and displays `4.2°C`, `Today: 4.2°C – 7.1°C`, and `11:00 UTC: 5.5°C` after clicking **Retry**.
- **Production build:** `npm --prefix jcarrasco2-systems/app run build` compiled `/api/weather` as a dynamic (`ƒ`) server route with zero TypeScript or lint errors.

Why does the browser never call the external API directly?

It probably doesn't because some data might not be necessarily need to be on the app. It probably also prevents it from timing out or just taking really long to load.
