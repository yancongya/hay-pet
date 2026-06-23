# AGENTS.md — Hay!Pet Project Guide

## Project Overview

Hay!Pet is a Vue 3 pet growth tracking and intelligent analysis web application.
Frontend lives in `hay-pet-front/`. All commands below run from that directory.

## Tech Stack

- **Framework**: Vue 3 + Vite 5
- **State Management**: Pinia (Composition API style stores)
- **UI Library**: Element Plus (globally registered, zh-CN locale)
- **Routing**: Vue Router 4
- **Backend**: Supabase (auth, PostgreSQL, storage)
- **Language**: Mixed JS/TS — stores use `.ts`, most other files use `.js`
- **Styling**: SCSS + scoped CSS in SFCs
- **Charts**: ECharts + Chart.js
- **AI**: WebLLM (`@mlc-ai/web-llm`), Modelfusion
- **Testing**: Vitest + @vue/test-utils + jsdom

## Build / Dev / Test Commands

All commands run from `hay-pet-front/`:

```bash
npm install                  # Install dependencies
npm run dev                  # Start Vite dev server (port 5195)
npm run dev:with-proxy       # Start dev server + local proxy (recommended)
npm run build                # Production build → dist/
npm run preview              # Preview production build
npm run test                 # Run all tests with Vitest
npm run test -- --run        # Run tests once (no watch mode)
npm run test -- --reporter verbose  # Verbose test output
npx vitest run src/components/__tests__/PetForm.test.js  # Run a single test file
npx vitest run -t "应该正确渲染表单"                      # Run a single test by name
npm run proxy                # Run proxy server only
```

## Project Structure

```
hay-pet-front/
├── src/
│   ├── assets/              # Static assets, images, styles
│   ├── components/          # Reusable Vue components
│   │   └── __tests__/       # Component tests
│   ├── composables/         # Vue composable functions (use*.js)
│   ├── config/              # App configuration
│   ├── router/              # Vue Router config (index.js)
│   ├── services/            # Business logic services
│   │   ├── storage/         # Multi-provider storage adapters
│   │   ├── migration/       # Data migration services
│   │   ├── media/           # Media handling
│   │   ├── cache/           # Caching services
│   │   └── metadata/        # Metadata services
│   ├── stores/              # Pinia stores (.ts files)
│   ├── styles/              # Global SCSS styles
│   ├── types/               # TypeScript type definitions
│   ├── utils/               # Utility functions
│   ├── views/               # Page-level components
│   ├── App.vue              # Root component
│   ├── main.js              # App entry point
│   └── test-setup.js        # Vitest setup (global mocks)
├── test/                    # Additional test files
├── public/                  # Public static files
├── scripts/                 # Build/utility scripts (proxy-server.js)
├── supabase/                # Supabase config/migrations
├── database/                # Database schemas
├── .env.example             # Environment variable template
├── vite.config.js           # Vite configuration
└── vitest.config.js         # Vitest configuration
```

## Code Conventions

### Component Style
- Use **Vue 3 SFC** (`.vue` files) with `<template>`, `<script>`, `<style scoped>`
- Root component (`App.vue`) uses Options API (`export default { setup() {} }`)
- Child components and views use `<script setup>` where possible
- Element Plus components are globally registered — no need to import them in templates

### Imports
- Use `@/` alias for src-relative imports (e.g., `import { supabase } from '@/utils/supabase'`)
- Vue APIs: `import { ref, computed, onMounted } from 'vue'`
- Element Plus icons imported individually from `@element-plus/icons-vue`
- Third-party libs imported at top of `<script setup>` or `setup()` function

### State Management (Pinia)
- Stores use Composition API style: `defineStore('name', () => { ... })`
- Store files are TypeScript (`.ts`): `src/stores/pet.ts`, `src/stores/dashboard.ts`
- Define interfaces for store data shapes (e.g., `export interface Pet { ... }`)
- Export `use*Store` composables

### TypeScript
- Type definitions go in `src/types/` directory
- Stores (`.ts`) use full typing with interfaces
- JS files use JSDoc comments for complex functions when needed
- The project is mixed JS/TS — new stores should be `.ts`, new utils/services can be `.js`

### Naming Conventions
- **Components**: PascalCase files (`PetForm.vue`, `SidebarMenu.vue`)
- **Views**: PascalCase with `View` suffix (`HomeView.vue`, `WeightTrackingView.vue`)
- **Stores**: camelCase with `use` prefix (`usePetStore`, `useDashboardStore`)
- **Composables**: camelCase with `use` prefix (`usePetConfig`, `useStorageManager`)
- **Utils/Services**: camelCase (`supabase.js`, `credentialManager.js`)
- **Test files**: `ComponentName.test.js` in `__tests__/` directories
- **CSS classes**: kebab-case (`pet-avatar`, `welcome-card`)

### Async Operations
- Use `async/await` for all async operations (Supabase, S3, AI APIs)
- Wrap async calls in try/catch with meaningful error messages
- Use `loading` and `error` refs in components for UI state
- Supabase responses destructure as `{ data, error }` — always check `error`

### Error Handling
- Use `console.error()` for errors, `console.log()` for debug info
- Element Plus `ElMessage` for user-facing notifications
- Graceful fallbacks: app initializes even if settings fail
- Supabase mock object provided when not configured (development mode)

### Testing
- Test framework: Vitest with jsdom environment
- Test utilities: `@vue/test-utils` (`mount`, `shallowMount`)
- Mock Supabase in tests using `vi.fn()` with chainable API mocks
- Use `vi.mock()` for module mocks, `vi.clearAllMocks()` in `beforeEach`
- Test descriptions use Chinese: `describe('组件名')`, `it('应该...')`
- Stubs for complex Element Plus components: `'el-card': { template: '<div><slot/></div>' }`
- Setup file: `src/test-setup.js` (mocks ElMessage, FileReader, URL)

### Environment Variables
- Prefix: `VITE_` (Vite convention)
- Template: `.env.example` → copy to `.env` (gitignored)
- Key vars: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`
- Access via: `import.meta.env.VITE_*`

### CSS/SCSS
- Use `<style scoped>` in SFCs for component-scoped styles
- Global styles in `src/style.css` and `src/styles/`
- SCSS available with `sass` package (modern compiler API)
- Responsive design with `@media` queries (768px, 480px breakpoints)
- Element Plus CSS imported globally in `main.js`

### Routing
- Routes defined in `src/router/index.js`
- Lazy-loaded routes: `component: () => import('../views/XxxView.vue')`
- Chinese route params use `encodeURIComponent`/`decodeURIComponent`
- Route guards in `router.beforeEach()` for auth and param handling

## Key Patterns

### Supabase Client
- Single instance exported from `src/utils/supabase.js`
- Provided to components via `app.provide('supabase', supabase)` in `main.js`
- Injected in components: `const supabase = inject('supabase')`
- Mock fallback when env vars are missing

### Storage Architecture
- Multi-provider storage via Strategy pattern (`src/services/storage/`)
- `StorageManager` manages registered strategies (Supabase, BinfenCloud, 123Pan)
- `initializeStorageManager()` called in `main.js` after settings init

### Global Events
- Uses `window.dispatchEvent(new CustomEvent('eventName', { detail }))` for cross-component communication
- Common events: `petChanged`, `petsUpdated`, `currentPetChanged`, `credentialsLoaded`

## Deployment

- Build: `npm run build` → `dist/` directory
- Host: GitHub Pages (static hosting)
- Supabase handles backend (no separate server needed)
