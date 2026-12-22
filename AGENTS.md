# AGENTS.md — Today's Weather

## Core Goal & Persona

- **Core Goal:** Deliver a fast, glanceable, single-page view of today's weather (current conditions, hourly temperature curve, sun/daylight, wind, UV, precipitation, and atmosphere) with zero friction.
- **Primary Persona:** **Daily Commuter / Traveler** — needs an immediate, under-5-second check of today's temperature, condition, rain risk, wind, and daylight on mobile or desktop.

## Push-Back Rules

When a requested change conflicts with any rule below, **push back explicitly** and propose a compliant alternative before writing code:

1. **Above-the-fold mobile priority (`390×844`):** Keep the current temperature, weather condition, and feels-like / high-low summary visible above the `390×844` mobile fold. Reject oversized hero chrome, stacked banners, or extra header rows that push primary readings below the fold.
2. **No blocking gates:** Never introduce onboarding modals, settings gates, cookie walls, or login prompts before displaying the forecast.
3. **Honest fallback instead of infinite spinners:** On network/API failure or invalid payloads, surface an explicit fallback/error notice with a **Retry** action (`IsSample` banner / `role="status"` notice) rather than an infinite loading skeleton or silent failure.
4. **Single source of formatting truth:** Route all unit conversions, condition labels, themes, icons, wind directions, and daylight calculations through `WeatherMath`, and all city-local timestamps through `Home.razor`'s `LocalNow` (`DateTime.UtcNow.AddSeconds(UtcOffsetSeconds)`). Never duplicate conversion math or display raw UTC times in components.
5. **Preserve single-page glanceable scope:** Reject multi-day/14-day forecast tabs, heavy charting libraries, or unrelated dashboard widgets that dilute the today-first experience.

## Blazor WASM & Weather Domain Invariants

- **Keyless Open-Meteo boundary:** Forecast, air quality, and geocoding are fetched client-side from keyless Open-Meteo APIs (`api.open-meteo.com`, `air-quality-api.open-meteo.com`, `geocoding-api.open-meteo.com`). Never store API keys or secrets in `wwwroot/`, `telemetry-config.js`, or client-side configuration.
- **Attribution & fallback transparency:** Preserve the `"Weather data by Open-Meteo"` footer attribution link and the explicit `IsSample` banner whenever sample/fallback data is shown.
- **Schema validation & bounded timeouts:** Preserve `WeatherService.IsValid(Forecast)` validation and bounded HTTP timeouts (8s forecast, 3s optional air quality) so slow or malformed responses fail fast to `WeatherService.Sample()`.
- **Minimal client storage:** Keep `localStorage` (`src/TodaysWeather/wwwroot/weather.js`) strictly limited to non-sensitive preferences (`weather-city`, `weather-fahrenheit`).
- **No raw HTML injection:** Never render external API strings via `MarkupString`.
- **Development-only mock seeding:** Query-string mock states (`?mock=...`) must remain gated behind `IWebAssemblyHostEnvironment.IsDevelopment()` and never alter Production behavior.

## UX Dispatch Bindings

- **Design System:** `src/TodaysWeather/wwwroot/css/app.css` (`:root` CSS custom properties, `.theme-*` weather-reactive gradients, `@media (max-width: 650px)` mobile layout; no `*.razor.css` isolated styles).
- **Dev-only Seeded URLs** *(active only when `IWebAssemblyHostEnvironment.IsDevelopment()` is `true`)*:
  - `/?mock=clear-day` — Clear sky, 23 °C, low precipitation, good AQI
  - `/?mock=storm-warning` — Thunderstorm, high wind gusts, 90% precipitation probability
  - `/?mock=offline-stale` — Sample fallback forecast with offline stale-data notice
  - `/?mock=api-error` — Sample fallback forecast with temporary API unavailability notice
  - `/?mock=empty-location` — Sample fallback forecast with location-unavailable prompt
- **Security & Protected Paths** *(require explicit review before editing)*:
  - `.github/`
  - `src/TodaysWeather/TodaysWeather.csproj`
  - `tests/TodaysWeather.Tests/TodaysWeather.Tests.csproj`
  - `src/TodaysWeather/Program.cs`
  - `src/TodaysWeather/wwwroot/index.html`
  - `src/TodaysWeather/wwwroot/telemetry-config.js`
  - `infra/`
  - `builder.yaml`
- **Test Command:**
  ```sh
  dotnet test --configuration Release --verbosity normal
  ```
- **Visual Snapshot Command** *(run against a local dev server, e.g. `dotnet run --project src/TodaysWeather --urls http://localhost:5000`)*:
  ```sh
  node scripts/visual-snapshot.mjs --url http://localhost:5000
  ```
  Captures viewport-clipped `390x844` mobile and `1280x800` desktop PNGs to `.visual-proof/` (gitignored).
- **CI-parity Guardrails Command:**
  ```sh
  dotnet build -warnaserror --configuration Release && dotnet format --verify-no-changes && dotnet test --no-build --configuration Release && dotnet list package --vulnerable
  ```
