// Chrome injects each function on its own. Keep them independent of popup globals.
export function readProfile(origin, path) {
  if (location.origin !== origin || location.pathname !== path) return null;
  const profile = document.querySelector('dialog[open] [data-drop-profile="eligible"]');
  if (!profile || !profile.getClientRects().length) return null;
  const details = {};
  for (const name of ['firstName', 'middleName', 'lastName', 'birthDate', 'address', 'address2', 'city', 'zip', 'email']) {
    const field = profile.querySelector(`[data-drop-field="${name}"]`);
    const value = field?.textContent.trim() || '';
    if (value.length > 254 || (!value && !['middleName', 'address2'].includes(name))) return null;
    details[name] = value;
  }
  return details;
}

export function fillForm(origin, path, details) {
  if (location.origin !== origin || location.pathname !== path) return 0;
  const sample = location.protocol === 'chrome-extension:' && path === '/popup.html';
  const gateway = sample || (origin === 'https://auth.cdt.ca.gov' && path === '/authentication/identify');
  const portal = origin === 'https://consumer.drop.privacy.ca.gov' && path === '/dropRequest';
  if (!gateway && !portal) return 0;
  let count = 0;
  function byLabel(label) {
    const matches = Array.from(document.querySelectorAll('label'))
      .filter(item => item.textContent.trim().toLowerCase() === label.toLowerCase());
    return matches.length === 1 ? matches[0].control : null;
  }
  function set(field, value) {
    if (!value || !field || field.matches(':disabled') || field.readOnly || !field.getClientRects().length) return;
    if (field instanceof HTMLSelectElement) {
      if (field.selectedIndex > 0) return;
      const option = Array.from(field.options).find(item =>
        item.value === value || item.textContent.trim() === value ||
        (/^\d+$/.test(value) && Number(item.value) === Number(value) && item.value !== ''));
      if (!option || option.disabled || option.index === 0) return;
      field.value = option.value;
    } else {
      if (!(field instanceof HTMLInputElement) || !['text', 'tel', 'email', 'date'].includes(field.type) ||
          field.value || (field.maxLength > 0 && value.length > field.maxLength)) return;
      field.value = value;
    }
    if (!field.value) return;
    field.dispatchEvent(new Event('input', { bubbles: true }));
    field.dispatchEvent(new Event('change', { bubbles: true }));
    count++;
  }

  const [year, month, day] = details.birthDate.split('-');
  if (gateway) {
    const first = document.getElementById('FirstName');
    const last = document.getElementById('LastName');
    if (!first || !last || !document.getElementById('PhysicalAddress')) return 0;
    set(first, details.firstName);
    set(last, details.lastName);
    set(document.getElementById('MiddleName'), details.middleName);
    set(document.getElementById('BirthDate-month'), month);
    set(document.getElementById('BirthDate-day'), day);
    set(document.getElementById('BirthDate-year'), year);
    set(document.getElementById('PhysicalAddress'), details.address);
    set(document.getElementById('PhysicalAddress2'), details.address2);
    set(document.getElementById('City'), details.city);
    set(document.getElementById('Zip'), details.zip);
    set(document.getElementById('contactInput'), details.email);
  } else {
    const first = byLabel('First name');
    const last = byLabel('Last name');
    if (!first || !last) return 0;
    set(first, details.firstName);
    set(last, details.lastName);
    set(byLabel('Middle name'), details.middleName);
    const birth = byLabel('Date of birth');
    if (birth?.type === 'date') set(birth, details.birthDate);
    set(byLabel('ZIP code'), details.zip);
    set(byLabel('Email address'), details.email);
  }
  return count;
}
