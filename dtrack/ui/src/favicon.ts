import { DataProvider, fetchUtils } from 'react-admin';

/**
 * Custom favicon (power users only). The image is stored in the database
 * (api.set_favicon / api.clear_favicon); the UI's nginx serves it at
 * /favicon.png and falls back to the built-in file when none is set.
 */

/** Must match the limit in the database (internal.favicon). */
export const MAX_FAVICON_BYTES = 64 * 1024;

export const FAVICON_ACCEPT = '.png,.ico,image/png,image/x-icon,image/vnd.microsoft.icon';

type HttpClient = (
  url: string,
  options?: fetchUtils.Options,
) => Promise<{ status: number; json: unknown }>;

export interface FaviconMethods {
  /** Upload a PNG or ICO, base64-encoded. */
  setFavicon: (image: string) => Promise<unknown>;
  /** Go back to the built-in favicon. */
  clearFavicon: () => Promise<unknown>;
}

export const withFaviconMethods = <T extends DataProvider>(
  provider: T,
  httpClient: HttpClient,
  apiUrl: string,
): T & FaviconMethods => ({
  ...provider,
  setFavicon: (image: string) =>
    httpClient(`${apiUrl}/rpc/set_favicon`, {
      method: 'POST',
      body: JSON.stringify({ image }),
    }),
  clearFavicon: () => httpClient(`${apiUrl}/rpc/clear_favicon`, { method: 'POST' }),
});

export const fileToBase64 = async (file: File): Promise<string> => {
  const bytes = new Uint8Array(await file.arrayBuffer());
  let binary = '';
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(binary);
};

/**
 * Point the tab icon at a fresh URL so the browser fetches the current
 * favicon instead of a copy it cached before an upload. Called on app start
 * and after the favicon changes.
 */
export const reloadFavicon = (version: number): void => {
  document
    .querySelectorAll<HTMLLinkElement>('link[rel~="icon"]')
    .forEach((link) => (link.href = `/favicon.png?v=${version}`));
};
