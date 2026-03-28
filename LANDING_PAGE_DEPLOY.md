# SnapClear Landing Page

This repo now includes a static landing page for SnapClear:

- `/Users/jianping/Screenshot Cleaner/index.html`
- `/Users/jianping/Screenshot Cleaner/styles.css`
- `/Users/jianping/Screenshot Cleaner/script.js`
- `/Users/jianping/Screenshot Cleaner/vercel.json`

## What is included

- Conversion-focused hero section
- Feature breakdown
- Comparison vs. the Photos app
- Product screen mockups
- App Store CTA buttons
- Vercel-ready static deployment config

## GitHub

Push the repository as usual:

```bash
git add index.html styles.css script.js vercel.json LANDING_PAGE_DEPLOY.md
git commit -m "Add SnapClear landing page"
git push origin <your-branch>
```

## Vercel

1. Import the GitHub repo into Vercel.
2. Framework preset: `Other`
3. Root directory: repo root
4. Build command: leave empty
5. Output directory: leave empty
6. Deploy

Because this is a plain static site, Vercel can serve it directly without a build step.
