# Hay!Pet Web

Vue 3 + TypeScript + Vite client with Pinia and Ant Design Vue.
This directory owns the Web UI, API consumers and Web tests; shared contracts
and acceptance rules live in [development standards](../docs/development-standards.md).

## Local Development

Run from `frontend/` with Node.js/npm compatible with the locked dependencies
in [package-lock.json](package-lock.json). Install with `npm ci`; do not update
the lockfile just to start the client.

Start the backend in another terminal, from the repository root:

```bash
make -C server setup
make -C server dev
```

Then, from `frontend/`:

```bash
npm ci
npm run dev
```

[vite.config.ts](vite.config.ts) sets port `5180` and proxies `/api` and
`/uploads` to `http://localhost:8080`. Check Vite's printed URL if the port is
occupied; select a free port rather than stopping another task's server.
The Docker Web endpoint also defaults to host port `5180`.

[src/api/client.ts](src/api/client.ts) defaults to `/api/v1` and accepts
`VITE_API_BASE_URL`. A client base-URL override does not reconfigure Vite's
upload proxy or other transport paths. Keep local overrides in ignored
`.env.local`; never put passwords or tokens in `VITE_*` client variables.
Use the managed `bwvault` workflow for persistent credentials.

Log into a real backend account for functional development. Demo/mock views
are visual fallbacks, not persistence or cross-client evidence. Web/Flutter
checks must confirm the same backend origin and authenticated user ID.

## Checks

Commands below run from `frontend/` and are defined in [package.json](package.json):

```bash
npm run typecheck
npm run test:run
npm run check
npm run build
```

`npm run test` is the interactive Vitest entry. `check` combines type checking
with the existing import and API-call static checks; it does not call a live
backend. `build` type-checks and writes `dist/`. `npm run preview` serves that
build; it still needs the backend for real data and is not deployment or
current-source acceptance evidence by itself.

For real-account and browser journeys, use the canonical commands in the
[script catalog](../scripts/README.md). Unit tests, static checks and builds
prove only their own scope, not final UI, cross-client or native behavior.

## Source and Documentation

- [src/router/](src/router/), [src/views/](src/views/): routes and page wiring.
- [src/components/](src/components/): reusable Web UI.
- [src/stores/](src/stores/), [src/composables/](src/composables/): client state and shared behavior.
- [src/api/](src/api/): backend consumers; routes are registered in [FastAPI main](../server/src/main.py).
- [Documentation index](../docs/README.md), [governance](../docs/repository-governance.md), [project architecture](../.planning/PROJECT.md).
- [Current plan](../docs/PLAN.md): progress and remaining work, not this README.
