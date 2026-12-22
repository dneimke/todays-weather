(() => {
    const connectionString = window.__APP_INSIGHTS_CONNECTION_STRING__;
    if (!connectionString || typeof connectionString !== "string") {
        return;
    }

    const script = document.createElement("script");
    script.src = "https://js.monitor.azure.com/scripts/b/ai.3.gbl.min.js";
    script.async = true;
    script.crossOrigin = "anonymous";
    script.onload = () => {
        const sdk = window.Microsoft?.ApplicationInsights?.ApplicationInsights;
        if (!sdk) {
            return;
        }

        const appInsights = new sdk({
            config: {
                connectionString,
                enableAutoRouteTracking: true,
                disableFetchTracking: false
            }
        });
        appInsights.loadAppInsights();
        appInsights.trackPageView();
        window.appInsights = appInsights;
    };

    document.head.appendChild(script);
})();
