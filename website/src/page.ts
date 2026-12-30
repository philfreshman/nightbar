import { renderIconDefs } from './icons.ts'
import { renderFooter } from './sections/footer.ts'
import { renderHero } from './sections/hero.ts'
import { renderHowItWorks } from './sections/how-it-works.ts'
import { renderInstall } from './sections/install.ts'
import { renderMenuSection } from './sections/menu.ts'
import { renderNotFound } from './sections/not-found.ts'
import { renderPoints } from './sections/points.ts'
import { renderQuestions } from './sections/questions.ts'
import { renderTopbar } from './sections/topbar.ts'

/** The landing page body. vite.config.ts renders it into index.html at build time. */
export function renderPage(): string {
    return /* HTML */ `
        ${renderIconDefs()} ${renderTopbar('')}
        <main id="top" class="rail">
            ${renderHero()} ${renderPoints()} ${renderHowItWorks()} ${renderMenuSection()}
            ${renderQuestions()} ${renderInstall()}
        </main>
        ${renderFooter('')}
    `
}

/** The body of the page for paths the site does not have, rendered into 404.html. */
export function renderNotFoundPage(): string {
    return /* HTML */ `
        ${renderIconDefs()} ${renderTopbar('/')}
        <main id="top" class="rail">${renderNotFound()}</main>
        ${renderFooter('/')}
    `
}
