# Memorial Hill Weather (iOS)

Native SwiftUI iOS weather app styled after the Apple iOS Weather UI, locked exclusively to the **Memorial Hill Backyard Weather Station (Midway, UT)** with an integrated **Forecast Model Switcher** (`HRRR`, `ECMWF IFS`, `NOAA GFS`, `DWD ICON`, `NCEP NAM`, and `Best Match Blend`).

## Zero-Friction TestFlight Deployment (Invites `jeffrey.x.parker@gmail.com`)

### Option A: Automated Cloud Build via GitHub Actions (No Mac / No Xcode Needed)
1. Push this folder to a new GitHub repository (`main` branch).
2. In **App Store Connect → Users and Access → Integrations → App Store Connect API**, generate an **Admin / App Manager** `.p8` API key.
3. Add 4 repository secrets under **GitHub → Settings → Secrets and variables → Actions**:
   - `ASC_KEY_ID`: Your 10-character Key ID
   - `ASC_ISSUER_ID`: Your Issuer UUID
   - `ASC_KEY_CONTENT`: Base64 string of your `.p8` file (`base64 -i AuthKey_XXXX.p8 | pbcopy`)
   - `APPLE_TEAM_ID`: Your 10-character Apple Developer Team ID
4. Trigger the **Build & Deploy to TestFlight** workflow. It compiles the app on `macos-15`, uploads the build to App Store Connect, creates the `Backyard Testers` group, and sends the TestFlight email invite directly to **`jeffrey.x.parker@gmail.com`**.

### Option B: One-Command Mac Script
If you are on a Mac with Xcode installed, export the four environment variables (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_CONTENT`, `APPLE_TEAM_ID`) and run:
```bash
./deploy_testflight.sh
```

## Connecting Custom Netlify Endpoint Fields
`MemorialHillWeather/Services/WeatherService.swift` checks `https://memorialhillweather.netlify.app/api/station.json` (`StationConfig.customStationEndpoint`) first for live backyard hardware readings before falling back to Midway/Memorial Hill model telemetry (`40.5065, -111.4610`, `5,680 ft`). If your Netlify SPA uses a different JSON path or serverless function URL, update `customStationEndpoint` in `StationConfig`.
