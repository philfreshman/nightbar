import { expect, test, type Locator, type Page } from '@playwright/test'
import { ids, installCommand, links } from '../src/site.ts'

/**
 * Script errors and console errors, which include Content Security Policy violations. The
 * browser also logs a page served with a 404 status as an error; pass its path when that is
 * expected, so only other failures count.
 */
function collectErrors(page: Page, expectedMissingPath?: string): string[] {
    const errors: string[] = []
    page.on('pageerror', (error) => errors.push(error.message))
    page.on('console', (message) => {
        if (message.type() !== 'error') return
        if (expectedMissingPath && message.location().url.endsWith(expectedMissingPath)) return
        errors.push(message.text())
    })
    return errors
}

/** e2e/serve.ts serves a stand-in analytics script that marks the page once it ran. */
async function expectAnalyticsLoaded(page: Page): Promise<void> {
    await expect(page.locator('html')).toHaveAttribute('data-analytics', 'loaded')
}

/** The sections the page links to, by their URL fragment and heading. */
const sections = {
    how: { hash: '#how', heading: 'Three layers. One of them is ours.' },
    install: { hash: '#install', heading: 'Download, drag, done.' },
} as const

async function expectLinkScrollsTo(
    page: Page,
    link: Locator,
    section: { hash: string; heading: string },
): Promise<void> {
    await link.click()
    await expect(page).toHaveURL(new RegExp(`${section.hash}$`))
    await expect(page.getByRole('heading', { name: section.heading })).toBeInViewport()
}

test.describe('the landing page', () => {
    let errors: string[]

    test.beforeEach(async ({ page }) => {
        errors = collectErrors(page)
        await page.goto('/')
    })

    test.afterEach(() => {
        expect(errors).toEqual([])
    })

    test('runs its scripts to the end under the production Content Security Policy', async ({
        page,
    }) => {
        // Analytics starts last in main.ts, so it loading means everything before it ran.
        await expectAnalyticsLoaded(page)
    })

    test('shows the title, headings and install command', async ({ page }) => {
        await expect(page).toHaveTitle(/Nightbar/)
        const title = page.getByRole('heading', { level: 1 })
        await expect(title).toContainText('Hide the notch')
        await expect(title).toContainText('Go black with Nightbar')
        for (const heading of [
            'No notch. No glare.',
            'Three layers. One of them is ours.',
            'That is the whole menu.',
            'Good to know.',
            'Download, drag, done.',
        ]) {
            await expect(page.getByRole('heading', { level: 2, name: heading })).toBeAttached()
        }
        await expect(page.getByText(installCommand).first()).toBeVisible()
    })

    test('links to the source on GitHub', async ({ page }) => {
        const footer = page.getByRole('contentinfo')

        await expect(footer.getByRole('link', { name: 'GitHub' })).toHaveAttribute(
            'href',
            links.repository,
        )
        await expect(footer.getByRole('link', { name: 'Releases' })).toHaveAttribute(
            'href',
            links.releases,
        )
        await expect(page.getByRole('link', { name: 'Source' })).toHaveAttribute(
            'href',
            links.repository,
        )
    })

    test('asks for a star in the top bar', async ({ page }) => {
        const starLink = page
            .getByRole('navigation', { name: 'Site' })
            .getByRole('link', { name: 'Star on GitHub' })

        await expect(starLink).toBeVisible()
        await expect(starLink).toHaveAttribute('href', links.repository)
    })

    test('keeps the star link on screen on the narrowest phones', async ({ page }) => {
        await page.setViewportSize({ width: 320, height: 700 })

        await expect(page.getByRole('link', { name: 'Star on GitHub' })).toBeInViewport({
            ratio: 1,
        })
    })

    test('scrolls to a section from the hero and the footer', async ({ page }) => {
        await expectLinkScrollsTo(
            page,
            page.getByRole('main').getByRole('link', { name: 'How it works' }),
            sections.how,
        )
        await expectLinkScrollsTo(
            page,
            page.getByRole('contentinfo').getByRole('link', { name: 'Install', exact: true }),
            sections.install,
        )

        await page.getByRole('link', { name: 'Nightbar home' }).click()
        await expect(page.getByRole('heading', { level: 1 })).toBeInViewport()
    })

    test('scrolls to a section from the top bar', { tag: '@desktop' }, async ({ page }) => {
        const topBar = page.getByRole('navigation', { name: 'Site' })

        await expectLinkScrollsTo(
            page,
            topBar.getByRole('link', { name: 'Install' }),
            sections.install,
        )
        await expectLinkScrollsTo(
            page,
            topBar.getByRole('link', { name: 'How it works' }),
            sections.how,
        )
    })

    test('hides the top bar section links on a phone', { tag: '@phone' }, async ({ page }) => {
        const topBar = page.getByRole('navigation', { name: 'Site' })

        for (const name of ['Install', 'How it works']) {
            const link = topBar.getByRole('link', { name, includeHidden: true })
            // toBeHidden also passes for a link that is missing, so check it is there first.
            await expect(link).toBeAttached()
            await expect(link).toBeHidden()
        }
    })

    test('copies the install command', async ({ page, context }) => {
        await context.grantPermissions(['clipboard-read', 'clipboard-write'])
        // By what it copies: its accessible name changes to "Copied install command".
        const button = page.locator(`button[commandfor="${ids.installCommand}"]`)

        await button.click()

        await expect(button).toContainText('Copied')
        await expect(page.getByRole('status').first()).toHaveText('Install command copied')
        expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(installCommand)
    })

    test('opens an answer when its question is clicked', async ({ page }) => {
        const answer = page.getByText('the black notch blends into it')

        await expect(answer).toBeHidden()
        await page.getByText('How do I hide the notch on a MacBook?').click()
        await expect(answer).toBeVisible()
    })

    test('pauses and plays the demo', async ({ page }) => {
        const toggle = page.getByRole('button', { name: 'Pause demo' })

        await toggle.click()
        await expect(page.getByRole('button', { name: 'Play demo' })).toBeVisible()

        await page.getByRole('button', { name: 'Play demo' }).click()
        await expect(page.getByRole('button', { name: 'Pause demo' })).toBeVisible()
    })

    test('fits the screen without scrolling sideways', async ({ page }) => {
        const overflow = await page.evaluate(
            () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
        )

        expect(overflow).toBeLessThanOrEqual(0)
    })
})

test('shows the current time in the demo menu bar', async ({ page }) => {
    await page.clock.setFixedTime(new Date(2026, 10, 30, 9, 5))
    await page.goto('/')

    await expect(page.locator(`#${ids.clock}`)).toHaveText('Mon 09:05 AM')
})

test('keeps the demo still and hides its toggle with reduced motion', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' })
    await page.goto('/')
    await expectAnalyticsLoaded(page)

    await expect(page.locator(`#${ids.demoToggle}`)).toBeHidden()
})

test.describe('the not found page', () => {
    const unknownPath = '/no-such-page'
    let errors: string[]

    test.beforeEach(({ page }) => {
        errors = collectErrors(page, unknownPath)
    })

    test.afterEach(() => {
        expect(errors).toEqual([])
    })

    test('answers an unknown path with a 404 and a way back', async ({ page }) => {
        const response = await page.goto(unknownPath)

        expect(response?.status()).toBe(404)
        await expect(page).toHaveTitle('Page not found · Nightbar')
        await expect(page.getByRole('heading', { level: 1 })).toHaveText('This page is dark')

        await page.getByRole('link', { name: 'Back to Nightbar' }).click()
        await expect(page).toHaveURL(/\/$/)
        await expect(page.getByRole('heading', { level: 1 })).toContainText('Hide the notch')
    })

    test('leads to a section of the landing page', async ({ page }) => {
        await page.goto(unknownPath)

        await expectLinkScrollsTo(
            page,
            page.getByRole('contentinfo').getByRole('link', { name: 'Install', exact: true }),
            sections.install,
        )
    })

    test('fits the screen without scrolling sideways', async ({ page }) => {
        await page.goto(unknownPath)

        const overflow = await page.evaluate(
            () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
        )
        expect(overflow).toBeLessThanOrEqual(0)
    })
})
