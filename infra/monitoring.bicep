@description('Name of the Builder app used as a prefix for monitoring resources.')
param appName string

@description('Azure region for the Log Analytics workspace and Application Insights resource.')
param location string = resourceGroup().location

@description('Name of the Log Analytics workspace.')
param workspaceName string = '${appName}-logs'

@description('Name of the Application Insights resource.')
param appInsightsName string = '${appName}-ai'

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspace.id
  }
}

@description('Application Insights connection string for browser telemetry.')
output connectionString string = appInsights.properties.ConnectionString

@description('Resource ID of the Application Insights component.')
output appInsightsId string = appInsights.id

@description('Resource ID of the Log Analytics workspace.')
output workspaceId string = logAnalyticsWorkspace.id
