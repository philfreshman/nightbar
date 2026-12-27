import { icon } from '../icons.ts'
import { links, type LandingPagePath } from '../site.ts'

export function renderTopbar(landingPage: LandingPagePath): string {
    return /* HTML */ `
        <header class="topbar rail">
            <a class="skip-link" href="#top">Skip to content</a>
            <a class="brand" href="${landingPage}#top" aria-label="Nightbar home">
                ${icon('mark', { className: 'brand-mark' })}
                <span>Nightbar</span>
            </a>
            <nav class="topbar-links" aria-label="Site">
                <a class="section-link" href="${landingPage}#how">How it works</a>
                <a class="section-link" href="${landingPage}#install">Install</a>
                <a class="chip star-link" href="${links.repository}">
                    ${icon('star', { size: 14 })}
                    <span>Star<span class="star-link-place"> on GitHub</span></span>
                </a>
            </nav>
        </header>
    `
}
