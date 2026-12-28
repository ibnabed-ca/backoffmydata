# DROP Autofill for Chrome

Version 0.2.1 helps Back Off My Data customers fill California's DROP and AccessCA forms. You decide when to copy and fill. You review the form, verify your identity and submit the request yourself.

## Audit the code

Give your AI the [source link](https://github.com/ibnabed-ca/backoffmydata/tree/drop-autofill-v0.2.1/extension) or inspect the files yourself. Share only the link.

> Review the manifest and every script in this folder. Which pages can the extension read? Trace each personal field from source to storage and destination. What can trigger a network request, form submission or uninstall? Check expiry, cancellation, hidden fields and any permissions the extension could misuse. Cite file names and line numbers for any concern.

- [manifest.json](manifest.json) lists the permissions. No permanent website access is requested.
- [popup.js](popup.js) checks the active tab and handles each click. It keeps the profile in Chrome session memory for up to 15 minutes. The profile includes names, birth date, address and account email.
- [forms.js](forms.js) reads only the displayed profile and fills matching empty form fields on the approved California pages. The page can react to input and change events.
- [worker.js](worker.js) clears the profile on expiry. You can also clear it immediately.

The extension has no analytics, background network client, remote code or external dependencies. The extension does not read verification codes, submit a deletion request or record a receipt. California's pages control their own handling of the data you enter.

## Try it

On a new tab with no profile stored, open the extension and choose **Try sample autofill**, then **Fill sample details**. The same field-filling function fills six fields inside the extension using fictional values. This sample needs no account or network access.

Load this folder in Chrome under **Extensions → Developer mode → Load unpacked**. Open an active entitlement with saved DROP details and select **Use my details**. On the identity form, select **Fill my details** to keep the extension for the next form. On your last form select **Fill and remove extension**. A successful fill clears temporary data and asks Chrome to confirm removal. A failed fill leaves the extension available. Review the results before continuing.

The package contains manifest.json, icon.png, popup.html, popup.css, popup.js, forms.js, worker.js and LICENSE. To compare a ZIP with this folder, extract it into a separate directory and compare those eight files byte for byte.

[Extension privacy notice](PRIVACY.md) · [MIT license](LICENSE)
