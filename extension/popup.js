import { readProfile, fillForm } from './forms.js';

const portal = 'https://consumer.drop.privacy.ca.gov';
const gateway = 'https://auth.cdt.ca.gov';
const storefronts = ['https://www.backoffmydataca.com', 'https://backoffmydataca.com'];
const message = document.querySelector('#message');
const action = document.querySelector('#action');
const finish = document.querySelector('#finish');
const open = document.querySelector('#open');
const clear = document.querySelector('#clear');
const remove = document.querySelector('#remove');
const alarm = 'clear-drop-details';
const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
const page = new URL(tab?.url ?? 'about:blank');
const source = storefronts.includes(page.origin) && /^\/products\/(gold|platinum|diamond)$/.test(page.pathname);
const destination = (page.origin === gateway && page.pathname === '/authentication/identify') ||
  (page.origin === portal && page.pathname === '/dropRequest');

async function forget() {
  await chrome.storage.session.remove('profile');
  await chrome.alarms.clear(alarm);
  open.hidden = true;
  clear.hidden = true;
  finish.hidden = true;
  if (!source) action.hidden = true;
}

async function run(func, args = []) {
  const [result] = await chrome.scripting.executeScript({ target: { tabId: tab.id }, func, args });
  return result.result;
}

async function currentProfile() {
  const { profile } = await chrome.storage.session.get('profile');
  if (profile && profile.expires > Date.now()) return profile;
  if (profile) await forget();
}

const saved = await currentProfile();
const sample = document.querySelector('#sample');
const preview = document.querySelector('#preview');
sample.hidden = !!saved || source || destination;
sample.onclick = () => preview.showModal();
document.querySelector('#sample-close').onclick = () => preview.close();
document.querySelector('#sample-fill').onclick = () => {
  const fields = preview.querySelectorAll('input');
  for (const field of fields) {
    field.readOnly = false;
    field.value = '';
  }
  const count = fillForm(location.origin, location.pathname, {
    firstName: 'Alex', lastName: 'Example', birthDate: '1990-01-01',
    address: '10 Example Street', city: 'Sample City', zip: '90001', email: 'alex@example.invalid',
  });
  for (const field of fields) field.readOnly = true;
  document.querySelector('#sample-result').textContent = `Filled ${count} sample fields.`;
};
clear.hidden = !saved;
open.hidden = !saved || !source;
if (source) {
  action.textContent = 'Use my details';
  action.hidden = false;
  message.textContent = 'Copy the DROP details shown in Entitlements into temporary extension memory for 15 minutes.';
} else if (destination && saved) {
  action.textContent = 'Fill my details';
  action.hidden = false;
  finish.hidden = false;
  message.textContent = 'Fill empty fields on this page. Keep the extension for the next form or remove it after filling. You review and submit.';
} else if (saved) {
  message.textContent = 'Continue to the California form, then reopen this extension to fill your details.';
}

async function useDetails(removeAfterFill) {
  action.disabled = finish.disabled = true;
  try {
    if (source) {
      const details = await run(readProfile, [page.origin, page.pathname]);
      if (!details) {
        message.textContent = 'Open a paid entitlement with your saved DROP details first.';
        return;
      }
      const expires = Date.now() + 15 * 60 * 1000;
      await chrome.alarms.create(alarm, { when: expires });
      await chrome.storage.session.set({ profile: { details, expires } });
      clear.hidden = false;
      open.hidden = false;
      message.textContent = 'Details ready for 15 minutes. Open DROP, then use this extension again on the form.';
    } else {
      const profile = await currentProfile();
      if (!profile) {
        message.textContent = 'Your details expired. Reopen Entitlements to start again.';
        return;
      }
      const count = await run(fillForm, [page.origin, page.pathname, profile.details]);
      message.textContent = count
        ? `Filled ${count} fields. Review the form before continuing.`
        : 'No matching empty fields found. You can continue manually.';
      if (count && removeAfterFill) await uninstall();
    }
  } catch {
    message.textContent = 'Couldn’t access this page. Reopen the extension on the form.';
  } finally { action.disabled = finish.disabled = false; }
}
action.onclick = () => useDetails(false);
finish.onclick = () => useDetails(true);
open.onclick = () => chrome.tabs.create({ url: portal + '/' });
clear.onclick = async () => {
  await forget();
  message.textContent = 'Your temporary details have been cleared.';
};
async function uninstall() {
  await forget();
  message.textContent = 'Temporary details cleared. Confirm removal in Chrome.';
  try {
    await chrome.management.uninstallSelf({ showConfirmDialog: true });
  } catch {
    message.textContent = 'Temporary details cleared. The extension is still installed.';
  }
}
remove.onclick = uninstall;
