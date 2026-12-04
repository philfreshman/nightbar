/**
 * Serves the built site in dist/ the way Vercel does, for the end-to-end tests: with the headers
 * from vercel.json, so the Content Security Policy applies, with 404.html for unknown paths, and
 * with a stand-in for the Web Analytics script, which only Vercel serves.
 */
import { readFile } from 'node:fs/promises'
import { createServer } from 'node:http'
import { extname, join, normalize } from 'node:path'

interface ServedFile {
    body: Buffer | string
    type: string
}

interface HeaderRule {
    source: string
    headers: { key: string; value: string }[]
}

const root = new URL('..', import.meta.url).pathname
const distFolder = join(root, 'dist')
const port = Number(process.env.PORT ?? 8041)

const vercelConfig = JSON.parse(await readFile(join(root, 'vercel.json'), 'utf8')) as {
    headers: HeaderRule[]
}

const contentTypes: Record<string, string> = {
    '.html': 'text/html; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.svg': 'image/svg+xml',
    '.png': 'image/png',
    '.webp': 'image/webp',
    '.woff2': 'font/woff2',
    '.json': 'application/json',
    '.sh': 'text/plain; charset=utf-8',
}

/** Vercel answers a path the site does not have with this page and a 404 status. */
const notFoundPagePath = '/404.html'

/** The stand-in analytics script marks the page, so a test can see that it ran. */
const analyticsScript = {
    path: '/_vercel/insights/script.js',
    body: 'document.documentElement.dataset.analytics = "loaded"\n',
}

/** vercel.json sources are path patterns like `/assets/(.*)`; every rule that matches applies. */
function headersFor(path: string): [string, string][] {
    return vercelConfig.headers
        .filter((rule) => new RegExp(`^${rule.source}$`).test(path))
        .flatMap((rule) => rule.headers.map(({ key, value }): [string, string] => [key, value]))
}

/** The file a URL path names in dist/, or null for a path that leads outside it. */
function distPath(path: string): string | null {
    const fullPath = join(distFolder, normalize(path === '/' ? '/index.html' : path))
    return fullPath.startsWith(distFolder) ? fullPath : null
}

async function readDistFile(fullPath: string): Promise<ServedFile | null> {
    try {
        const type = contentTypes[extname(fullPath)] ?? 'application/octet-stream'
        return { body: await readFile(fullPath), type }
    } catch {
        return null
    }
}

async function fileFor(path: string): Promise<ServedFile | null> {
    if (path === analyticsScript.path) {
        return { body: analyticsScript.body, type: contentTypes['.js'] }
    }
    const fullPath = distPath(path)
    return fullPath ? readDistFile(fullPath) : null
}

createServer(async (request, response) => {
    const path = new URL(request.url ?? '/', 'http://localhost').pathname
    const file = await fileFor(path)
    if (file) {
        response.writeHead(200, [['Content-Type', file.type], ...headersFor(path)])
        response.end(file.body)
        return
    }
    const notFoundPage = await fileFor(notFoundPagePath)
    if (!notFoundPage) {
        response.writeHead(404).end('Not found')
        return
    }
    response.writeHead(404, [['Content-Type', notFoundPage.type], ...headersFor(path)])
    response.end(notFoundPage.body)
}).listen(port, () => {
    console.log(`Serving dist/ on http://localhost:${port}`)
})
