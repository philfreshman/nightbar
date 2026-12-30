import { icon } from '../icons.ts'
import { ids, links } from '../site.ts'
import { renderDesktop } from './desktop.ts'
import { renderGetNightbar } from './get-nightbar.ts'

/**
 * Pauses and plays the looping demo, so it can be stopped (WCAG 2.2.2 Pause, Stop, Hide).
 * Hidden until demo.ts starts the loop: without JavaScript or with reduced motion nothing moves.
 */
function renderDemoToggle(): string {
    return /* HTML */ `
        <div class="demo-controls">
            <button class="chip demo-toggle" type="button" id="${ids.demoToggle}" hidden>
                ${icon('pause', { className: 'icon-pause', size: 14 })}
                ${icon('play', { className: 'icon-play', size: 14 })}
                <span class="demo-toggle-label">Pause demo</span>
            </button>
        </div>
    `
}

export function renderHero(): string {
    return /* HTML */ `
        <section class="hero" aria-labelledby="hero-title">
            <div class="hero-head">
                ${icon('mark', { className: 'hero-mark' })}
                <p class="kicker">Free Mac app · source available</p>
                <h1 id="hero-title">
                    Hide the notch<br />Go black with
                    <span class="accent">Nightbar</span>
                </h1>
                <p class="lede">
                    Nightbar turns the macOS menu bar solid black with white icons. The MacBook
                    notch blends in, and your wallpaper stays untouched.
                </p>
                ${renderGetNightbar(ids.installCommand)}
                <div class="actions">
                    <a class="button ghost" href="#how"
                        >How it works ${icon('arrow', { size: 18 })}</a
                    >
                    <a class="button ghost" href="${links.repository}">
                        ${icon('github', { size: 16 })} Source
                    </a>
                </div>
            </div>
            <div class="storm">
                <div class="screen-slot">${renderDesktop()}</div>
                ${renderDemoToggle()}
            </div>
        </section>
    `
}
