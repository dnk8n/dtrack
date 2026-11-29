# 5. Audit, settings and FAQs

## 5.1 Audit log

<a id="aud-001"></a>**AUD-001** Every insert, update and delete of application data MUST be
recorded, per changed field, with: when, the transaction it belonged to, the
acting employee (id and sign-in name), the record (table and primary key),
the field, the operation, and the old and new values. Changes made on the
user's behalf by the server (memberships, role-driving triggers) are
recorded the same way.
*Verified by:* [TC-OPS-004](../development/test-cases.md#tc-ops-004) (audit history survives a restore); per-change
content is not yet verified.

<a id="aud-002"></a>**AUD-002** The acting employee MUST come from the request's authenticated
identity ([SEC-003](02-identity-and-access.md#sec-003)). Changes made without one (onboarding, operator commands)
are recorded with no employee.
*Verified by:* [TC-SCH-010](../development/test-cases.md#tc-sch-010), [TC-ONB-002](../development/test-cases.md#tc-onb-002).

<a id="aud-003"></a>**AUD-003** New record types and fields added later MUST be audited without
extra work, unless explicitly excluded.
*Verified by:* [TC-FAV-007](../development/test-cases.md#tc-fav-007) (the one exclusion works because the rest is
automatic).

<a id="aud-004"></a>**AUD-004** The favicon's image bytes MUST NOT be stored in the audit log.
Who changed the favicon, when, and its media type are recorded.
*Verified by:* [TC-FAV-007](../development/test-cases.md#tc-fav-007).

<a id="aud-005"></a>**AUD-005** The audit log MUST travel with backups and be restored with them,
with the transaction ordering preserved (later changes after a restore sort
after the restored history).
*Verified by:* [TC-OPS-004](../development/test-cases.md#tc-ops-004), [TC-OPS-001](../development/test-cases.md#tc-ops-001) (manual).

<a id="aud-006"></a>**AUD-006** The audit log is for operators and analysts, not end users: it
MUST NOT be exposed through the HTTP interface. Operators MUST be able to
list transactions (latest first, or slowest first) and the field changes in
one transaction.
*Verified by:* Not yet verified. Operator queries are in the
[data guide](../data/README.md).

## 5.2 Custom favicon

<a id="fav-001"></a>**FAV-001** Reading the favicon MUST work without authentication and return
the stored image with its media type, or "not found" (404) when none is set.
Responses MUST tell browsers to revalidate (`Cache-Control: no-cache`).
*Verified by:* [TC-FAV-002](../development/test-cases.md#tc-fav-002), [TC-FAV-003](../development/test-cases.md#tc-fav-003), [TC-FAV-102](../development/test-cases.md#tc-fav-102), [TC-FAV-104](../development/test-cases.md#tc-fav-104).

<a id="fav-002"></a>**FAV-002** Setting the favicon takes the image as base64. The server MUST
derive the media type from the file's signature, never from the client:
PNG (`89 50 4E 47 0D 0A 1A 0A`) is `image/png`, ICO (`00 00 01 00`) is
`image/x-icon`. Anything else, including SVG (which can carry script and
would be served from the application's own origin), MUST be refused.
*Verified by:* [TC-FAV-004](../development/test-cases.md#tc-fav-004), [TC-FAV-005](../development/test-cases.md#tc-fav-005), [TC-FAV-006](../development/test-cases.md#tc-fav-006).

<a id="fav-003"></a>**FAV-003** The image MUST be between 1 byte and 64 KiB. Invalid base64,
an empty image or a larger one MUST be refused with a client error (400)
that leaves the current favicon unchanged.
*Verified by:* [TC-FAV-006](../development/test-cases.md#tc-fav-006), [TC-FAV-103](../development/test-cases.md#tc-fav-103).

<a id="fav-004"></a>**FAV-004** A new favicon replaces the previous one ([DOM-050](01-domain.md#dom-050)). Clearing it
returns the site to the built-in favicon.
*Verified by:* [TC-FAV-005](../development/test-cases.md#tc-fav-005), [TC-FAV-104](../development/test-cases.md#tc-fav-104).

<a id="fav-005"></a>**FAV-005** The web app MUST serve the current favicon at `/favicon.png` on
its own origin and fall back to the built-in image whenever the stored one
is missing or can't be fetched (API down included). A newly uploaded favicon
MUST show after a reload and in a new tab, even where the browser cached the
built-in one.
*Verified by:* [TC-E2E-060](../development/test-cases.md#tc-e2e-060), [TC-E2E-061](../development/test-cases.md#tc-e2e-061), [TC-E2E-062](../development/test-cases.md#tc-e2e-062).

<a id="fav-006"></a>**FAV-006** The favicon MUST be stored with the application data, so it
survives software updates and is included in backups.
*Verified by:* [TC-FAV-001](../development/test-cases.md#tc-fav-001).

## 5.3 FAQs

<a id="faq-001"></a>**FAQ-001** An FAQ has a question, an answer, an optional integer priority
and a published flag. Lists are ordered by priority, lowest first.
*Verified by:* [TC-FAQ-101](../development/test-cases.md#tc-faq-101).

<a id="faq-002"></a>**FAQ-002** The answer is rich text (a safe subset of HTML). Clients MUST
sanitise it before display.
*Verified by:* Not yet verified.

<a id="faq-003"></a>**FAQ-003** Visibility and authorship follow [ACC-060](02-identity-and-access.md#acc-060): unpublished FAQs are
drafts that only power users see.
*Verified by:* [TC-FAQ-001](../development/test-cases.md#tc-faq-001), [TC-FAQ-102](../development/test-cases.md#tc-faq-102), [TC-FAQ-104](../development/test-cases.md#tc-faq-104).
