import { icon, type IconName } from '../icons.ts'

interface Point {
    icon: IconName
    title: string
    text: string
}

const points: Point[] = [
    {
        icon: 'notch',
        title: 'The notch blends in',
        text: 'On MacBook Pro and MacBook Air, the cutout disappears into one clean black edge.',
    },
    {
        icon: 'contrast',
        title: 'Readable on any wallpaper',
        text: 'White icons on solid black, instead of a see-through menu bar.',
    },
    {
        icon: 'wallpaper',
        title: 'Your wallpaper stays yours',
        text: 'Never edited or replaced. Turn Nightbar off and it is all back.',
    },
]

function renderPoint({ icon: name, title, text }: Point, index: number): string {
    return /* HTML */ `
        <article>
            <div class="point-top">
                ${icon(name, { className: 'point-icon' })}
                <span class="label">0${index + 1}</span>
            </div>
            <h3>${title}</h3>
            <p>${text}</p>
        </article>
    `
}

export function renderPoints(): string {
    return /* HTML */ `
        <section class="points" aria-labelledby="points-title">
            <div class="section-head">
                <p class="eyebrow"><span>01</span> Why Nightbar</p>
                <h2 id="points-title">No notch. No glare.</h2>
            </div>
            <div class="points-grid">${points.map(renderPoint).join('')}</div>
        </section>
    `
}
