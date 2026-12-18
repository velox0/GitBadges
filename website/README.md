# GitBadges website

The [GitBadges site](https://gitbadges.velox0.com) includes an interactive sample repository and the latest macOS preview.

## Local preview

Use Node.js 24. From `website/`, run the following commands to install dependencies, test the site and start the Fastify server at [localhost](http://127.0.0.1:4173).

```sh
npm ci
npm test
npm start
```

To include the latest DMG and checksum in the local preview, run this command from the repository root.

```sh
gh release download --pattern 'GitBadges.dmg*' --dir website/public/downloads
```

## Deployment

The [website workflow](../.github/workflows/website.yml) deploys to Cloudflare Pages when files under `website/public/` change on `main`, after a successful [app release](../docs/development.md#distribution), or when you run it manually on `main`. Website changes reuse the latest DMG. Tagged releases use the website from `main`.

Pull requests that change website code or its workflow run checks only. Editing this guide or the site tests does not deploy the site.

Set `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN` in GitHub Actions secrets. Grant the token Pages Edit for the hosting account. The workflow provisions the Direct Upload project and registers the custom hostname. Point `gitbadges.velox0.com` at the project's `pages.dev` address in DNS.

Every production deploy downloads the latest private release and verifies its SHA-256 checksum. The workflow publishes the DMG and checksum under `/downloads/` and adds the same version identifier to both links. The repository stays private.
