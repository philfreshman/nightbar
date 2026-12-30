import { links } from '../site.ts'

interface Question {
    question: string
    /** Trusted HTML, so answers can hold links. */
    html: string
}

/** What people ask before they install, in the words they search with. */
const questions: Question[] = [
    {
        question: 'How do I hide the notch on a MacBook?',
        html: 'Install Nightbar and switch it on. The menu bar turns black, so the black notch blends into it. This works on every MacBook Pro and MacBook Air with a notch.',
    },
    {
        question: 'Can macOS make the menu bar black without an app?',
        html: 'There is no setting for it. Since macOS Tahoe the menu bar is see-through by default. Show Menu Bar Background only tints it from your wallpaper, and Reduce Transparency turns it gray.',
    },
    {
        question: 'Does it work on a Mac without a notch?',
        html: 'Yes. Nightbar runs on any Mac with macOS 14 or later, and turns the menu bar black on external displays too.',
    },
    {
        question: 'Is Nightbar free?',
        html: `Yes. Nightbar is free, and its <a href="${links.repository}">source code</a> is public on GitHub.`,
    },
]

function renderQuestion({ question, html }: Question): string {
    return /* HTML */ `
        <details>
            <summary><h3>${question}</h3></summary>
            <p>${html}</p>
        </details>
    `
}

export function renderQuestions(): string {
    return /* HTML */ `
        <section class="questions" id="questions" aria-labelledby="questions-title">
            <div class="section-head">
                <p class="eyebrow"><span>04</span> Questions</p>
                <h2 id="questions-title">Good to know.</h2>
            </div>
            <div class="questions-list">${questions.map(renderQuestion).join('')}</div>
        </section>
    `
}
