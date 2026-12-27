interface IconShape {
    viewBox: string
    content: string
}

/** Wraps line-icon paths in the shared 1.5px round stroke, so the set stays consistent. */
function line(paths: string): string {
    return /* HTML */ `
        <g
            fill="none"
            stroke="currentColor"
            stroke-width="1.5"
            stroke-linecap="round"
            stroke-linejoin="round"
        >
            ${paths}
        </g>
    `
}

/**
 * The macOS arrow, traced from a macOS 27 screenshot. The path is the arrow's core; a black
 * stroke rounds its corners and a wider white stroke under it draws the outline.
 */
const cursorPath =
    'M2.5 2.59L23.79 25.8H13.22L18.61 38.68A2.06 2.06 0 0 1 14.79 40.22L9.64 27.6L2.5 34.28Z'

/** The thunder N: two stems joined by a diagonal that breaks like a lightning bolt. */
const markPath = 'M4 4H9L18 13V16.5L23 21.5V4H28V28H23L14 19V15.5L9 10.5V28H4Z'

const shapes = {
    mark: {
        viewBox: '0 0 32 32',
        content: `<path d="${markPath}" fill="currentColor" />`,
    },
    apple: {
        viewBox: '0 0 14 17',
        content: /* HTML */ `
            <path
                d="M11.6 9.1c0-1.9 1.6-2.8 1.6-2.9-.9-1.3-2.2-1.4-2.7-1.5-1.1-.1-2.2.7-2.8.7-.6 0-1.5-.7-2.4-.6C4 4.8 2.8 5.5 2.2 6.7c-1.3 2.2-.3 5.5.9 7.3.6.9 1.3 1.9 2.3 1.8.9 0 1.3-.6 2.4-.6s1.4.6 2.4.6c1 0 1.6-.9 2.2-1.8.7-1 1-2 1-2.1 0 0-1.8-.7-1.8-2.8zM9.8 3.4c.5-.6.8-1.4.7-2.2-.7 0-1.6.5-2.1 1.1-.5.5-.9 1.4-.8 2.2.8.1 1.6-.4 2.2-1.1z"
                fill="currentColor"
            />
        `,
    },
    wifi: {
        viewBox: '0 0 20 16',
        content: /* HTML */ `
            <path
                d="M1.8 6.8a11.6 11.6 0 0 1 16.4 0M5.2 10.2a6.8 6.8 0 0 1 9.6 0"
                fill="none"
                stroke="currentColor"
                stroke-width="2.4"
                stroke-linecap="round"
            />
            <path
                d="M10 15 7.6 12.6a3.4 3.4 0 0 1 4.8 0z"
                fill="currentColor"
                stroke="currentColor"
                stroke-width="1.2"
                stroke-linejoin="round"
            />
        `,
    },
    battery: {
        viewBox: '0 0 26 12',
        content: /* HTML */ `
            <path d="M6 0H9V12H6A6 6 0 0 1 6 0Z" fill="currentColor" />
            <path d="M9 0H17A6 6 0 0 1 17 12H9Z" fill="currentColor" opacity=".45" />
            <path d="M24 4A2 2 0 0 1 24 8Z" fill="currentColor" opacity=".5" />
        `,
    },
    controlCenter: {
        viewBox: '0 0 20 16',
        content: /* HTML */ `
            <rect
                x="2.64"
                y="0.64"
                width="14.72"
                height="5.76"
                rx="2.88"
                fill="none"
                stroke="currentColor"
                stroke-width="1.28"
            />
            <rect x="4.6" y="1.76" width="5.8" height="3.52" rx="1.76" fill="currentColor" />
            <path
                d="M5.52 8.96H14.48A3.52 3.52 0 0 1 14.48 16H5.52A3.52 3.52 0 0 1 5.52 8.96ZM11.94 10.24H14.46A2.24 2.24 0 0 1 14.46 14.72H11.94A2.24 2.24 0 0 1 11.94 10.24Z"
                fill="currentColor"
                fill-rule="evenodd"
            />
        `,
    },
    cursor: {
        viewBox: '0 0 26 44.1',
        content: /* HTML */ `
            <g stroke-linejoin="round">
                <path d="${cursorPath}" fill="#fff" stroke="#fff" stroke-width="5" />
                <path d="${cursorPath}" fill="#000" stroke="#000" stroke-width="0.6" />
            </g>
        `,
    },
    contrast: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <circle cx="12" cy="12" r="8.5" />
            <path d="M12 3.5a8.5 8.5 0 0 1 0 17z" fill="currentColor" />
        `),
    },
    notch: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <rect x="2.75" y="4.5" width="18.5" height="15" rx="2.5" />
            <path
                d="M2.75 8.5h18.5V7a2.5 2.5 0 0 0-2.5-2.5H5.25A2.5 2.5 0 0 0 2.75 7z"
                fill="currentColor"
            />
        `),
    },
    wallpaper: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <rect x="2.75" y="4.5" width="18.5" height="15" rx="2.5" />
            <path d="m3 16.5 5-5 4.5 4.5 2.5-2.5 6 6" />
            <circle cx="16" cy="9" r="1.5" />
        `),
    },
    displays: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <rect x="2.75" y="5" width="11.5" height="8.5" rx="1.5" />
            <rect x="12.5" y="8.5" width="8.75" height="7" rx="1.5" />
            <path d="M6.5 17.5h4M8.5 13.5v4" />
        `),
    },
    spaces: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <rect x="6" y="9" width="15.25" height="10.5" rx="1.5" />
            <path d="M3 15V7.25c0-.83.67-1.5 1.5-1.5H17" />
        `),
    },
    shield: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <path d="M12 3 4.75 5.75v5.5c0 4.4 3 8 7.25 9.75 4.25-1.75 7.25-5.35 7.25-9.75v-5.5z" />
            <path d="m9 12 2.2 2.2L15.5 10" />
        `),
    },
    download: {
        viewBox: '0 0 24 24',
        content: line(
            /* HTML */ `<path
                d="M12 3.5v11m-4.5-4.5L12 14.5l4.5-4.5M4.5 17.5v1.25c0 .97.78 1.75 1.75 1.75h11.5c.97 0 1.75-.78 1.75-1.75V17.5"
            />`,
        ),
    },
    arrow: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `<path d="M5 12h14m-5.5-5.5L19 12l-5.5 5.5" />`),
    },
    pause: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `<path d="M9 6v12M15 6v12" />`),
    },
    play: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `<path d="M8 5.5v13l10.5-6.5z" />`),
    },
    copy: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <rect x="8.25" y="8.25" width="12" height="12" rx="2" />
            <path
                d="M15.75 5.5v-.25a1.5 1.5 0 0 0-1.5-1.5h-8.5a2 2 0 0 0-2 2v8.5a1.5 1.5 0 0 0 1.5 1.5h.25"
            />
        `),
    },
    star: {
        viewBox: '0 0 24 24',
        content: line(/* HTML */ `
            <path
                d="M12 3.5l2.63 5.33 5.87.85-4.25 4.15 1 5.85L12 16.92l-5.25 2.76 1-5.85L3.5 9.68l5.87-.85z"
            />
        `),
    },
    github: {
        viewBox: '0 0 16 16',
        content: /* HTML */ `
            <path
                fill="currentColor"
                d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0 0 16 8c0-4.42-3.58-8-8-8z"
            />
        `,
    },
} satisfies Record<string, IconShape>

export type IconName = keyof typeof shapes

interface IconOptions {
    className?: string
    id?: string
    /** Width and height in pixels. Without it, CSS sizes the icon. */
    size?: number
}

/** The blue-to-violet accent blend as an SVG paint, so the thunder N can use it as its fill. */
export function renderIconDefs(): string {
    return /* HTML */ `
        <svg class="icon-defs" width="0" height="0" aria-hidden="true">
            <linearGradient id="accent-blend" x1="0" y1="0" x2="1" y2=".2">
                <stop offset="0" style="stop-color: var(--accent)" />
                <stop offset="1" style="stop-color: var(--violet)" />
            </linearGradient>
        </svg>
    `
}

/** A decorative inline SVG icon, hidden from screen readers. */
export function icon(name: IconName, { className, id, size }: IconOptions = {}): string {
    const { viewBox, content } = shapes[name]
    const attributes = [
        className && `class="${className}"`,
        id && `id="${id}"`,
        `viewBox="${viewBox}"`,
        size && `width="${size}" height="${size}"`,
        'aria-hidden="true"',
    ]
        .filter(Boolean)
        .join(' ')

    return `<svg ${attributes}>${content}</svg>`
}
