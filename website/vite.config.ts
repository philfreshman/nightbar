import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { basename } from 'node:path'
import { fileURLToPath } from 'node:url'
import { defineConfig, lazyPlugins, type Plugin, type Rolldown } from 'vite-plus'
import { renderNotFoundPage, renderPage } from './src/page.ts'

const PAGE_PLACEHOLDER = '<!--page-->'

// install.sh lives at the repo root so people find it on GitHub; serve it at /install.sh too.
const installScript = new URL('../install.sh', import.meta.url)

/** Each HTML page and what renders its body. Vercel serves 404.html for unknown paths. */
const pages: Record<string, () => string> = {
    'index.html': renderPage,
    '404.html': renderNotFoundPage,
}

/**
 * Renders each page into its HTML file at build time, so the content is in the initial HTML
 * instead of being injected by JavaScript after load.
 * Runs before Vite's own HTML processing, so the asset paths in the markup still get hashed.
 */
function prerenderPages(): Plugin {
    return {
        name: 'nightbar-prerender-pages',
        transformIndexHtml: {
            order: 'pre',
            handler: (html, { filename }) => {
                const render = pages[basename(filename)]
                if (!render) throw new Error(`No page renders into ${filename}`)
                return html.replace(PAGE_PLACEHOLDER, render())
            },
        },
    }
}

type BundleOutput = Rolldown.OutputAsset | Rolldown.OutputChunk

/** Whether the page loads the built file: each page has its own stylesheet and script. */
function pageLoads(html: string, output: BundleOutput): boolean {
    return html.includes(`"/${output.fileName}"`)
}

function isStylesheetOf(html: string) {
    return (output: BundleOutput): output is Rolldown.OutputAsset =>
        output.type === 'asset' && output.fileName.endsWith('.css') && pageLoads(html, output)
}

function isEntryChunkOf(html: string) {
    return (output: BundleOutput): output is Rolldown.OutputChunk =>
        output.type === 'chunk' && output.isEntry && pageLoads(html, output)
}

/** Removes the matching outputs from the bundle, so they are not also written as files. */
function takeFromBundle<T extends BundleOutput>(
    bundle: Rolldown.OutputBundle | undefined,
    matches: (output: BundleOutput) => output is T,
): T[] {
    if (!bundle) return []

    const taken = Object.values(bundle).filter(matches)
    for (const output of taken) delete bundle[output.fileName]
    return taken
}

/** The URL path of a built file, escaped for use in a regular expression. */
function urlPathPattern(fileName: string): string {
    // Hashed asset names hold only letters, digits, '-', '_', '/' and dots.
    return `/${fileName}`.replaceAll('.', '\\.')
}

/**
 * Puts each page's built stylesheet straight into its HTML, so the first paint does not wait for
 * a second request. Each page has its own stylesheet, so nothing else would reuse it from cache.
 */
function inlineStylesheet(): Plugin {
    return {
        name: 'nightbar-inline-stylesheet',
        apply: 'build',
        transformIndexHtml: {
            order: 'post',
            handler: (html, { bundle }) => {
                for (const stylesheet of takeFromBundle(bundle, isStylesheetOf(html))) {
                    const href = urlPathPattern(stylesheet.fileName)
                    const link = new RegExp(`<link rel="stylesheet"[^>]*href="${href}"[^>]*>`)
                    const css = String(stylesheet.source)
                    html = html.replace(link, () => `<style>${css}</style>`)
                }
                return html
            },
        },
    }
}

/** Replaces the page's <script src> tag for an entry chunk with the chunk's code. */
function inlineEntryChunk(html: string, chunk: Rolldown.OutputChunk): string {
    if (chunk.code.includes('</script')) {
        throw new Error(`${chunk.fileName} contains </script, so it cannot be inlined`)
    }
    const src = urlPathPattern(chunk.fileName)
    const tag = new RegExp(`<script type="module"[^>]*src="${src}"[^>]*></script>`)
    return html.replace(tag, () => `<script type="module">${chunk.code}</script>`)
}

/** Allows the page's own scripts by their hashes, or no script at all on a page without any. */
function scriptSource(scripts: Rolldown.OutputChunk[]): string {
    if (scripts.length === 0) return "script-src 'none'"

    const scriptHashes = scripts.map((script) =>
        createHash('sha256').update(script.code).digest('base64'),
    )
    return `script-src ${scriptHashes.map((hash) => `'sha256-${hash}'`).join(' ')} 'strict-dynamic' https: 'unsafe-inline'`
}

function contentSecurityPolicy(scripts: Rolldown.OutputChunk[]): string {
    return [
        scriptSource(scripts),
        "object-src 'none'",
        "base-uri 'none'",
        "require-trusted-types-for 'script'",
    ].join('; ')
}

/**
 * Puts the page script straight into its HTML and allows it, and only it, by its hash in a
 * Content Security Policy; a page without a script allows none. A static page has no server
 * to stamp a fresh nonce on each response, so a hash is what lets the policy block any
 * injected script. The policy sits in a <meta> tag because the hash changes with every build;
 * vercel.json sends the directives that do not.
 *
 * 'strict-dynamic' trusts only the hashed script. Browsers that know it ignore 'unsafe-inline'
 * and https:, which are there only so browsers too old for hashes still run the page.
 */
function inlineScriptWithContentSecurityPolicy(): Plugin {
    return {
        name: 'nightbar-inline-script-csp',
        apply: 'build',
        transformIndexHtml: {
            order: 'post',
            handler: (html, { bundle }) => {
                const scripts = takeFromBundle(bundle, isEntryChunkOf(html))
                for (const script of scripts) {
                    html = inlineEntryChunk(html, script)
                }

                const policy = contentSecurityPolicy(scripts)
                const meta = `<meta http-equiv="Content-Security-Policy" content="${policy}" />`
                return html.replace(
                    /<meta charset="utf-8" \/>/,
                    (charset) => `${charset}\n        ${meta}`,
                )
            },
        },
    }
}

/**
 * Gives every font face `font-display: optional` in place of Fontsource's `swap`. The fonts are
 * preloaded, so they are almost always ready for the first paint; if one is not, the page keeps
 * the fallback font instead of swapping fonts under the reader. The text never waits hidden.
 */
const fontDisplayOptional = {
    postcssPlugin: 'nightbar-font-display-optional',
    Declaration: {
        'font-display': (declaration: { value: string }) => {
            declaration.value = 'optional'
        },
    },
}

function serveInstallScript(): Plugin {
    return {
        name: 'nightbar-install-script',
        configureServer(server) {
            server.middlewares.use('/install.sh', (_request, response) => {
                response.setHeader('Content-Type', 'text/plain; charset=utf-8')
                response.end(readFileSync(installScript))
            })
        },
        generateBundle() {
            this.emitFile({
                type: 'asset',
                fileName: 'install.sh',
                source: readFileSync(installScript),
            })
        },
    }
}

export default defineConfig({
    plugins: lazyPlugins(() => [
        prerenderPages(),
        inlineStylesheet(),
        inlineScriptWithContentSecurityPolicy(),
        serveInstallScript(),
    ]),
    build: {
        rolldownOptions: {
            input: Object.keys(pages).map((page) => fileURLToPath(new URL(page, import.meta.url))),
        },
    },
    css: { postcss: { plugins: [fontDisplayOptional] } },
    fmt: {
        singleQuote: true,
        semi: false,
        tabWidth: 4,
        ignorePatterns: ['dist/**'],
    },
    lint: {
        jsPlugins: [{ name: 'vite-plus', specifier: 'vite-plus/oxlint-plugin' }],
        rules: { 'vite-plus/prefer-vite-plus-imports': 'error' },
        options: { typeAware: true, typeCheck: true },
    },
    server: { port: 8040 },
    preview: { port: 8040 },
})
