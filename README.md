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

### 4. Automated CI/CD (GitHub Actions)

[`.github/workflows/ci-cd.yml`](.github/workflows/ci-cd.yml) builds, tests, and verifies publishing on pull requests and pushes to `main`, and deploys to Azure App Service Builder on pushes to `main` or manual `workflow_dispatch` runs using the ARM API (`Microsoft.Web/builderApps`, `2026-09-01-preview`).

Configure the following in **GitHub Repository Settings → Secrets and variables → Actions** (or in the `production` environment):

**Secrets** (for Azure OIDC login via `azure/login@v2`):
- `AZURE_CLIENT_ID` — Microsoft Entra application or user-assigned managed identity client ID with federated credentials for this repository and RBAC access to the Builder app.
- `AZURE_TENANT_ID` — Microsoft Entra tenant ID.
- `AZURE_SUBSCRIPTION_ID` — Azure subscription ID.

**Variables**:
- `BUILDER_RESOURCE_GROUP` — Azure resource group containing the Builder app.
- `BUILDER_APP_NAME` — Azure App Service Builder app name (for example, `todays-weather-as`).
- `BUILDER_DEPLOY_MODE` *(optional)* — `zip` (default, uploads the CI-tested source archive) or `github` (triggers a build from the connected GitHub branch).

> **Tip:** If you use `zip` mode in CI, consider disabling **Automatic deployments** in Builder Portal (**Settings → Deployment Settings**) so pushes to `main` do not trigger duplicate deployments.

#### Application Insights telemetry

The `deploy` job also deploys [`infra/monitoring.bicep`](infra/monitoring.bicep) to provision a Log Analytics workspace (`<app-name>-logs`) and an Application Insights resource (`<app-name>-ai`) in `BUILDER_RESOURCE_GROUP`. In `zip` deploy mode, it injects the resulting connection string into `telemetry-config.js` so the Blazor WebAssembly app sends browser page views, dependency calls, and unhandled errors to Application Insights. Ensure the `AZURE_CLIENT_ID` identity has `Contributor` (or `Monitoring Contributor` + `Log Analytics Contributor`) on `BUILDER_RESOURCE_GROUP`.

## Project structure

- `src/TodaysWeather/` — Blazor app, weather service, and static assets.
- `tests/TodaysWeather.Tests/` — weather calculations and service tests.
- `infra/monitoring.bicep` — Log Analytics workspace and Application Insights Bicep template.
- `builder.yaml` — Azure App Service Builder manifest.
- `.github/workflows/ci-cd.yml` & `.github/scripts/deploy-builder.sh` — CI build/test, monitoring provisioning, and Azure App Service Builder deployment.

## License

MIT — see [LICENSE](LICENSE).
