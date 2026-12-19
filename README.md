# Today's Weather

A beautiful, responsive single-page view of today's weather, wherever you are.

> This project was created to experiment with and try out **Azure App Service Builder** (preview).
>
> Live preview URL: https://todays-weather-as-1d290889.app.westus2.builderapps.dev/

![Today's Weather dashboard preview](docs/preview.png)

## Features

- Live forecasts and city search from the keyless Open-Meteo APIs, with optional air quality.
- Location detection, quick city switching, and saved location and temperature units.
- Hourly temperatures, daylight, wind, UV, precipitation, and atmospheric details.
- Weather-responsive backgrounds and a sample forecast when live data is unavailable.

## Tech stack

Blazor WebAssembly on .NET 10, CSS, minimal JavaScript interop, and xUnit.

## Quick start

```sh
git clone https://github.com/dneimke/todays-weather.git
cd todays-weather
dotnet run --project src/TodaysWeather
dotnet test
```

## Deploy to Azure App Service Builder (preview)

The repo includes a [builder.yaml](builder.yaml) manifest configured to build and serve the Blazor WebAssembly app as a static `.NET 10` site (`wwwroot`).

### Prerequisites

- Node.js 22+ and `npm`
- [GitHub CLI (`gh`)](https://cli.github.com/) (to download the Builder CLI release)
- An Azure subscription and a resource group in a supported preview region (`westus2`)

### 1. Install the Builder CLI

Download the latest `builder-cli-*` release from [`microsoft/azure-app-service-builder`](https://github.com/microsoft/azure-app-service-builder/releases) and install it globally:

```sh
gh release download builder-cli-v0.0.1 --repo microsoft/azure-app-service-builder --pattern "azure-builder-cli-*.tgz"
npm install --global ./azure-builder-cli-0.0.1.tgz
```

### 2. Sign in and validate

```sh
builder login --tenant <tenant-id>
builder manifest validate . --json
```

> If you use a personal Microsoft account, pass `--tenant <tenant-id>` for the Microsoft Entra directory that owns your Azure subscription.

### 3. Create the app and deploy from local source

```sh
builder app create \
  --name <app-name> \
  --subscription <subscription-id> \
  --resource-group <resource-group> \
  --location westus2 \
  --tenant <tenant-id> \
  --yes

builder app deploy \
  --name <app-name> \
  --subscription <subscription-id> \
  --resource-group <resource-group> \
  --source . \
  --tenant <tenant-id>
```

When deployment finishes, the CLI prints the live runtime URL (`https://<app-name>-*.app.westus2.builderapps.dev`).

> **Note:** On .NET 10 Blazor WebAssembly with `<OverrideHtmlAssetPlaceholders>true</OverrideHtmlAssetPlaceholders>`, [src/TodaysWeather/wwwroot/index.html](src/TodaysWeather/wwwroot/index.html) must include `<script type="importmap"></script>` in `<head>` so published builds emit the mapping for fingerprinted `_framework/dotnet.*.js` modules.

## Project structure

- `src/TodaysWeather/` — Blazor app, weather service, and static assets.
- `tests/TodaysWeather.Tests/` — weather calculations and service tests.
- `builder.yaml` — Azure App Service Builder manifest.

## License

MIT — see [LICENSE](LICENSE).
