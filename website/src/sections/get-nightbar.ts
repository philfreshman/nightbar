import { icon } from '../icons.ts'
import { links } from '../site.ts'
import { renderInstallCommand } from './install-command.ts'

/** The download button first, then the Terminal command for those who prefer one line. */
export function renderGetNightbar(commandId: string): string {
    return /* HTML */ `
        <div class="get-nightbar">
            <a class="button primary" href="${links.download}">
                ${icon('download', { size: 18 })} Download for Mac
            </a>
            <p class="get-note">macOS 14 or later · Signed and notarized by Apple</p>
            ${renderInstallCommand(commandId)}
        </div>
    `
}
