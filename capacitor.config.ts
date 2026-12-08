import type { CapacitorConfig } from '@capacitor/cli';
const config: CapacitorConfig = {
  appId: 'com.connectliberia.app',
  appName: 'ConnectLR',
  webDir: 'www',
  plugins: {
    SplashScreen: {
      launchShowDuration: 2200,
      launchAutoHide: true,
      backgroundColor: '#0038A8',
      androidScaleType: 'CENTER_CROP',
      showSpinner: false
    },
    StatusBar: { backgroundColor: '#0038A8', style: 'LIGHT' }
  },
  android: { allowMixedContent: false }
};
export default config;
