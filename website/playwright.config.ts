import { defineConfig, devices } from '@playwright/test'

const port = 8041
const isCI = Boolean(process.env.CI)

/** End-to-end tests: the built site in a real browser, served with its production headers. */
export default defineConfig({
    testDir: 'e2e',
    testMatch: '*.e2e.ts',
    forbidOnly: isCI,
    retries: isCI ? 1 : 0,
    reporter: isCI ? [['github'], ['list']] : 'list',
    use: {
        baseURL: `http://localhost:${port}`,
        trace: 'retain-on-failure',
        // A broken page script leaves controls hidden; fail fast instead of waiting 30 seconds.
        actionTimeout: 5_000,
    },
    projects: [
        // A test tagged @desktop or @phone runs only at that size.
        { name: 'desktop', use: { ...devices['Desktop Chrome'] }, grepInvert: /@phone/ },
        { name: 'phone', use: { ...devices['Pixel 7'] }, grepInvert: /@desktop/ },
    ],
    webServer: {
        command: 'vp run build && node e2e/serve.ts',
        url: `http://localhost:${port}`,
        env: { PORT: String(port) },
        reuseExistingServer: !isCI,
    },
})
