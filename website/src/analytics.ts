/** Where Vercel serves its Web Analytics script on the deployed site. */
const analyticsScriptUrl = '/_vercel/insights/script.js'

/** The part of the Trusted Types API used here; TypeScript's DOM typings do not have it yet. */
interface TrustedTypesWindow {
    trustedTypes?: {
        createPolicy(
            name: string,
            rules: { createScriptURL(url: string): string },
        ): { createScriptURL(url: string): unknown }
    }
}

/**
 * The CSP requires Trusted Types for script URLs, so a plain string in `script.src` throws.
 * This policy lets through the analytics script and nothing else.
 */
function trustedAnalyticsScriptUrl(): string {
    const { trustedTypes } = window as TrustedTypesWindow
    if (!trustedTypes) {
        return analyticsScriptUrl
    }
    const policy = trustedTypes.createPolicy('nightbar-analytics', {
        createScriptURL: (url: string) => {
            if (url !== analyticsScriptUrl) {
                throw new TypeError(`Blocked script URL: ${url}`)
            }
            return url
        },
    })
    // The DOM typings for script.src take only a string; a TrustedScriptURL is what the CSP wants.
    return policy.createScriptURL(analyticsScriptUrl) as unknown as string
}

/**
 * Loads Vercel Web Analytics, which counts page views on the deployed site. The page script adds
 * it, since the CSP's 'strict-dynamic' trusts only scripts that the hashed page script loads.
 */
export function startAnalytics(): void {
    if (!import.meta.env.PROD) {
        return
    }
    const script = document.createElement('script')
    script.src = trustedAnalyticsScriptUrl()
    script.defer = true
    document.head.append(script)
}
