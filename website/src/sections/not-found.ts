import { icon } from '../icons.ts'

/** What a visitor sees on a path the site does not have, with the ways back. */
export function renderNotFound(): string {
    return /* HTML */ `
        <section class="not-found" aria-labelledby="not-found-title">
            ${icon('mark', { className: 'hero-mark' })}
            <p class="kicker">Error 404 · page not found</p>
            <h1 id="not-found-title">This page is <span class="accent">dark</span></h1>
            <p class="lede">
                There is nothing here. The link may be old or have a typo. The menu bar is still
                black, though.
            </p>
            <div class="actions">
                <a class="button" href="/">Back to Nightbar ${icon('arrow', { size: 18 })}</a>
                <a class="button ghost" href="/#install">Install</a>
            </div>
        </section>
    `
}
