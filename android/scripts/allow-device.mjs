// Allows a device at a TEST server like a person in the browser, for the walk through an app in the emulator:
//   node scripts/allow-device.mjs http://<test-server>:<port> <CODE shown by the app>
// Works for MatPaper and MatPhoto. Only for test servers: it types the password of the test account.
const [base, code] = process.argv.slice(2);
if (!base || !code) {
  console.error('usage: node scripts/allow-device.mjs <server> <code>');
  process.exit(2);
}
const user = process.env.MAT_TEST_USER ?? 'admin@example.com';
const password = process.env.MAT_TEST_PASSWORD ?? 'Start12345';
const cookies = new Map();

async function request(path, options = {}) {
  const response = await fetch(new URL(path, base), { ...options, headers: { ...options.headers, cookie: [...cookies].map((pair) => pair.join('=')).join('; ') }, redirect: 'manual' });
  for (const line of response.headers.getSetCookie()) {
    const [, name, value] = line.match(/^([^=]+)=([^;]*)/);
    cookies.set(name, value);
  }
  return response;
}

async function submit(path, fields, handler) {
  const page = await request(path);
  const html = await page.text();
  const token = html.match(/name="__RequestVerificationToken"[^>]*value="([^"]+)"/)?.[1];
  if (!token) throw new Error(`no form on ${path} (${page.status})`);
  const names = [...html.matchAll(/name="([^"]+)"/g)].map((match) => match[1]);
  // the sign-in names its fields `Email` or `Input.Username`, depending on the app
  const body = new URLSearchParams(Object.entries(fields).map(([key, value]) => [names.find((name) => name === key || name === `Input.${key}`) ?? key, value]));
  body.set('__RequestVerificationToken', token);
  const answer = await request(handler ? `${path}${path.includes('?') ? '&' : '?'}handler=${handler}` : path, { method: 'POST', body });
  if (answer.status >= 400) throw new Error(`${path} answered ${answer.status}`);
}

await submit('/Account/Login', { Username: user, Email: user, Password: password });
await submit(`/Account/Apps/Link?code=${encodeURIComponent(code)}`, { Code: code }, 'Allow');
console.log('allowed');
