import { icon } from '../icons.ts'
import { ids, links } from '../site.ts'
import { renderGetNightbar } from './get-nightbar.ts'

interface Step {
    title: string
    /** Trusted HTML, so steps can use <strong>. */
    html: string
}

const steps: Step[] = [
    {
        title: 'Download',
        html: 'Get the latest release. Apple has checked and notarized it, so macOS opens it without a warning.',
    },
    {
        title: 'Drag it in',
        html: 'Open the disk image and drag <strong>Nightbar</strong> to <strong>Applications</strong>. Or paste the Terminal command, which does it for you.',
    },
    {
        title: 'Keep it',
        html: 'Turn on <strong>Launch at Login</strong> in its menu.',
    },
]

function renderStep({ title, html }: Step, index: number): string {
    return /* HTML */ `
        <li>
            <span class="step-number">0${index + 1}</span>
            <h3>${title}</h3>
            <p>${html}</p>
        </li>
    `
}

export function renderInstall(): string {
    return /* HTML */ `
        <section class="install" id="install" aria-labelledby="install-title">
            <div class="section-head">
                <p class="eyebrow"><span>04</span> Install</p>
                <h2 id="install-title">Download, drag, done.</h2>
            </div>
            <ol class="steps" role="list">
                ${steps.map(renderStep).join('')}
            </ol>
            <div class="install-cta">
                <p class="install-big">Lights out<span class="accent">.</span></p>
                ${renderGetNightbar(ids.installCommandClosing)}
                <a class="button ghost" href="${links.installScriptSource}">
                    Read the install script ${icon('arrow', { size: 18 })}
                </a>
            </div>
        </section>
    `
}
