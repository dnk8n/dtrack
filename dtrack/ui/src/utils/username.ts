/**
 * Most accounts follow the FirstName.LastName convention (the email local
 * part), but some special accounts (shared mailboxes, service or admin
 * accounts) do not. Nothing in the database or API depends on the format, so
 * the employee form only *warns* about it and never blocks a save.
 *
 * Letters (any script and case), apostrophes and hyphens are accepted in
 * each part, e.g. "Jean-Luc.O'Neill" or "dean.kayton".
 */
const STANDARD_USERNAME = /^\p{L}[\p{L}'-]*\.\p{L}[\p{L}'-]*$/u;

export const USERNAME_FORMAT_WARNING =
  'This username does not follow the usual "FirstName.LastName" format. ' +
  'That is fine for special accounts, and saving is still allowed.';

/** A non-blocking warning for an unusual username, or undefined if it looks standard. */
export const usernameFormatWarning = (value: unknown): string | undefined => {
  if (typeof value !== 'string' || value === '') return undefined;
  return STANDARD_USERNAME.test(value) ? undefined : USERNAME_FORMAT_WARNING;
};
