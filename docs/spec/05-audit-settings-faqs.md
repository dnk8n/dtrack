# 5. Audit, settings and FAQs

## 5.1 Audit log

**AUD-001** Every insert, update and delete of application data MUST be
recorded, per changed field, with: when, the transaction it belonged to, the
acting employee (id and sign-in name), the record (table and primary key),
the field, the operation, and the old and new values. Changes made on the
user's behalf by the server (memberships, role-driving triggers) are
recorded the same way.
*Verified by:* TC-OPS-004 (audit history survives a restore); per-change
content is not yet verified.

**AUD-002** The acting employee MUST come from the request's authenticated
identity (SEC-003). Changes made without one (onboarding, operator commands)
are recorded with no employee.
*Verified by:* TC-SCH-010, TC-ONB-002.

**AUD-003** New record types and fields added later MUST be audited without
extra work, unless explicitly excluded.
*Verified by:* TC-FAV-007 (the one exclusion works because the rest is
automatic).

**AUD-004** The favicon's image bytes MUST NOT be stored in the audit log.
Who changed the favicon, when, and its media type are recorded.
*Verified by:* TC-FAV-007.

**AUD-005** The audit log MUST travel with backups and be restored with them,
with the transaction ordering preserved (later changes after a restore sort
after the restored history).
*Verified by:* TC-OPS-004, TC-OPS-001 (manual).

**AUD-006** The audit log is for operators and analysts, not end users: it
MUST NOT be exposed through the HTTP interface. Operators MUST be able to
list transactions (latest first, or slowest first) and the field changes in
one transaction.
*Verified by:* Not yet verified. Operator queries are in the
[data guide](../data/README.md).

## 5.2 Custom favicon

**FAV-001** Reading the favicon MUST work without authentication and return
the stored image with its media type, or "not found" (404) when none is set.
Responses MUST tell browsers to revalidate (`Cache-Control: no-cache`).
*Verified by:* TC-FAV-002, TC-FAV-003, TC-FAV-102, TC-FAV-104.

**FAV-002** Setting the favicon takes the image as base64. The server MUST
derive the media type from the file's signature, never from the client:
PNG (`89 50 4E 47 0D 0A 1A 0A`) is `image/png`, ICO (`00 00 01 00`) is
`image/x-icon`. Anything else, including SVG (which can carry script and
would be served from the application's own origin), MUST be refused.
*Verified by:* TC-FAV-004, TC-FAV-005, TC-FAV-006.

**FAV-003** The image MUST be between 1 byte and 64 KiB. Invalid base64,
an empty image or a larger one MUST be refused with a client error (400)
that leaves the current favicon unchanged.
*Verified by:* TC-FAV-006, TC-FAV-103.

**FAV-004** A new favicon replaces the previous one (DOM-050). Clearing it
returns the site to the built-in favicon.
*Verified by:* TC-FAV-005, TC-FAV-104.

**FAV-005** The web app MUST serve the current favicon at `/favicon.png` on
its own origin and fall back to the built-in image whenever the stored one
is missing or can't be fetched (API down included). A newly uploaded favicon
MUST show after a reload and in a new tab, even where the browser cached the
built-in one.
*Verified by:* TC-E2E-060, TC-E2E-061, TC-E2E-062.

**FAV-006** The favicon MUST be stored with the application data, so it
survives software updates and is included in backups.
*Verified by:* TC-FAV-001.

## 5.3 FAQs

**FAQ-001** An FAQ has a question, an answer, an optional integer priority
and a published flag. Lists are ordered by priority, lowest first.
*Verified by:* TC-FAQ-101.

**FAQ-002** The answer is rich text (a safe subset of HTML). Clients MUST
sanitise it before display.
*Verified by:* Not yet verified.

**FAQ-003** Visibility and authorship follow ACC-060: unpublished FAQs are
drafts that only power users see.
*Verified by:* TC-FAQ-001, TC-FAQ-102, TC-FAQ-104.
