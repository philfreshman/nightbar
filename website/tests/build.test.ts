import { Window } from 'happy-dom'
import { createHash } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import { build } from 'vite-plus'
import { beforeAll, describe, expect, it } from 'vite-plus/test'

const projectRoot = fileURLToPath(new URL('..', import.meta.url))

interface BuildOutput {
    html: string
    notFoundHtml: string
    fileNames: string[]
    /** The text of each emitted file, by file name. */
    sources: Map<string, string>
}

type BuildResult = Awaited<ReturnType<typeof build>>

/** With `write: false` a build returns its output in memory; a watcher result (never used here) has none. */
function outputFiles(result: BuildResult) {
    if (Array.isArray(result)) {
        return result.flatMap((bundle) => bundle.output)
    }
    if ('output' in result) {
        return result.output
    }
    return []
}

function htmlPage(outputs: ReturnType<typeof outputFiles>, fileName: string): string {
    const page = outputs.find((file) => file.fileName === fileName)

    if (page?.type !== 'asset') {
        throw new Error(`The build did not emit ${fileName}`)
    }
    return String(page.source)
}

/** Runs the real production build in memory, so nothing is written to dist/. */
async function buildSite(): Promise<BuildOutput> {
    const result = await build({ root: projectRoot, logLevel: 'silent', build: { write: false } })
    const outputs = outputFiles(result)

    return {
        html: htmlPage(outputs, 'index.html'),
        notFoundHtml: htmlPage(outputs, '404.html'),
        fileNames: outputs.map((file) => file.fileName),
        sources: new Map(
            outputs.map((file) => [
                file.fileName,
                file.type === 'asset' ? String(file.source) : file.code,
            ]),
        ),
    }
}

function parseHtml(html: string): Document {
    const window = new Window()
    return new window.DOMParser().parseFromString(html, 'text/html') as unknown as Document
}

function inlineStylesheet(document: Document): string {
    return [...document.querySelectorAll('head style')].map((style) => style.textContent).join('')
}

function metaContent(document: Document, attribute: string): string | null | undefined {
    return document.querySelector(`meta[${attribute}]`)?.getAttribute('content')
}

function contentSecurityPolicy(document: Document): string {
    return (
        document
            .querySelector('meta[http-equiv="Content-Security-Policy"]')
            ?.getAttribute('content') ?? ''
    )
}

describe('production build', () => {
    let output: BuildOutput
    let document: Document

    beforeAll(async () => {
        output = await buildSite()
        document = parseHtml(output.html)
    })

    it('prerenders the page into index.html', () => {
        expect(output.html).not.toContain('<!--page-->')
        expect(document.querySelector('body > main#top h1 .accent')?.textContent).toBe('Nightbar')
    })

    it('describes the app to search engines in valid structured data', () => {
        const script = document.querySelector('script[type="application/ld+json"]')
        const data = JSON.parse(script?.textContent ?? '') as {
            '@graph': { '@type': string; description?: string }[]
        }

        expect(data['@graph'].map((entry) => entry['@type'])).toEqual([
            'WebSite',
            'SoftwareApplication',
        ])
        expect(data['@graph'][1].description).toBe(metaContent(document, 'name="description"'))
    })

    it('gives X the same share preview as Open Graph', () => {
        for (const name of ['title', 'description', 'image', 'image:alt']) {
            const openGraph = metaContent(document, `property="og:${name}"`)

            expect(openGraph, name).toBeTruthy()
            expect(metaContent(document, `name="twitter:${name}"`), name).toBe(openGraph)
        }
    })

    it('inlines the stylesheet with every section bundled in', () => {
        const css = inlineStylesheet(document)

        expect(document.querySelector('link[rel="stylesheet"]')).toBeNull()
        expect(output.fileNames.filter((fileName) => fileName.endsWith('.css'))).toEqual([])
        expect(css).not.toContain('@import')
        for (const selector of [
            '.topbar',
            '.screen',
            '.camera',
            '.menu-mock',
            '.questions',
            '.steps',
            '.footer',
        ]) {
            expect(css).toContain(selector)
        }
    })

    it('inlines the script and allows only it, by its hash, in the Content Security Policy', () => {
        const scripts = [...document.querySelectorAll('script[type="module"]')]
        const policy = contentSecurityPolicy(document)

        expect(scripts).toHaveLength(1)
        expect(scripts[0].hasAttribute('src')).toBe(false)
        expect(output.fileNames.filter((fileName) => fileName.endsWith('.js'))).toEqual([])

        const hash = createHash('sha256')
            .update(scripts[0].textContent ?? '')
            .digest('base64')
        expect(policy).toContain(`script-src 'sha256-${hash}' 'strict-dynamic'`)
        expect(policy).toContain("object-src 'none'")
        expect(policy).toContain("base-uri 'none'")
        expect(policy).toContain("require-trusted-types-for 'script'")
    })

    it('sets the Content Security Policy before any script', () => {
        const policyAt = output.html.indexOf('<meta http-equiv="Content-Security-Policy"')

        expect(policyAt).toBeGreaterThan(-1)
        expect(policyAt).toBeLessThan(output.html.indexOf('<script'))
    })

    it('preloads the Latin font files the stylesheet uses', () => {
        const preloads = [...document.querySelectorAll('link[rel="preload"][as="font"]')]
        const css = inlineStylesheet(document)

        expect(preloads).toHaveLength(3)
        for (const preload of preloads) {
            const href = preload.getAttribute('href') ?? ''
            expect(href).toMatch(/^\/assets\/[\w-]+-latin-wght-normal-[\w-]+\.woff2$/)
            expect(preload.hasAttribute('crossorigin')).toBe(true)
            expect(css).toContain(`url(${href})`)
        }
    })

    it('never hides text while a font loads, and never swaps fonts after the first paint', () => {
        const css = inlineStylesheet(document)
        const fontDisplays = css.match(/(?<![\w-])font-display:\s*\w+/g) ?? []

        expect(fontDisplays.length).toBeGreaterThan(0)
        for (const fontDisplay of fontDisplays) {
            expect(fontDisplay).toMatch(/optional$/)
        }
    })

    it('ships install.sh next to the page', () => {
        expect(output.fileNames).toContain('install.sh')
    })

    describe('404.html', () => {
        let notFoundPage: Document

        beforeAll(() => {
            notFoundPage = parseHtml(output.notFoundHtml)
        })

        it('prerenders the not found page and keeps it out of search results', () => {
            expect(output.notFoundHtml).not.toContain('<!--page-->')
            expect(notFoundPage.querySelector('body > main#top h1')?.textContent).toContain(
                'This page is dark',
            )
            expect(notFoundPage.querySelector('meta[name="robots"]')?.getAttribute('content')).toBe(
                'noindex',
            )
            expect(notFoundPage.querySelector('link[rel="canonical"]')).toBeNull()
        })

        it('inlines its own stylesheet, without the landing page sections', () => {
            const css = inlineStylesheet(notFoundPage)

            expect(notFoundPage.querySelector('link[rel="stylesheet"]')).toBeNull()
            expect(css).toContain('.not-found')
            expect(css).toContain('.topbar')
            expect(css).not.toContain('.menu-mock')
        })

        it('runs no script, and its Content Security Policy allows none', () => {
            const policy = contentSecurityPolicy(notFoundPage)

            expect(notFoundPage.querySelector('script')).toBeNull()
            expect(policy).toContain("script-src 'none'")
            expect(policy).toContain("require-trusted-types-for 'script'")
        })
    })
})
