// Run only in the production Actions job. Credentials are never part of public/.
const token = process.env.CLOUDFLARE_API_TOKEN;
const account = process.env.CLOUDFLARE_ACCOUNT_ID;
if (!token || !account) throw new Error('Cloudflare Actions secrets are missing.');
const project = 'gitbadges';
const hostname = 'gitbadges.velox0.com';
const collection = '/accounts/' + account + '/pages/projects';
const path = collection + '/' + project;

async function request(route, data, allowMissing = false) {
  const res = await fetch('https://api.cloudflare.com/client/v4' + route, {
    method: data ? 'POST' : 'GET',
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: data && JSON.stringify(data),
    signal: AbortSignal.timeout(30000)
  });
  const json = await res.json();
  if (allowMissing && res.status === 404) return null;
  if (!res.ok || !json.success) {
    throw new Error('Cloudflare HTTP ' + res.status + ' ' + json.errors.map(e => e.code + ' ' + e.message).join(', '));
  }
  return json.result;
}

if (process.argv[2] === 'prepare') {
  let site = await request(path, undefined, true);
  if (!site) site = await request(collection, { name: project, production_branch: 'main' });
  if (site.source?.type || site.production_branch !== 'main') {
    throw new Error('Existing Pages project is not a main-branch Direct Upload site.');
  }
  console.log('Cloudflare Pages project ready at https://' + site.subdomain);
} else if (process.argv[2] === 'domain') {
  const site = await request(path);
  const domains = await request(path + '/domains');
  const domain = domains.find(item => item.name === hostname) ??
    await request(path + '/domains', { name: hostname });
  console.log(hostname, domain.status, 'target', site.subdomain);
  if (domain.status !== 'active') {
    console.log('If DNS is not already configured, add CNAME ' + hostname + ' → ' + site.subdomain);
  }
} else throw new Error('Expected prepare or domain');
