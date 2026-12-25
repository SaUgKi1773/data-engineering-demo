<svelte:head>
  <meta name="apple-mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
  <meta name="apple-mobile-web-app-title" content="Cross-League" />
  <meta name="theme-color" content="#1d1d1f" />
  <link rel="apple-touch-icon" href="/apple-touch-icon.png" />
  <meta property="og:site_name" content="Krogvad Cross-League Analytics" />
  <meta property="og:type" content="website" />
</svelte:head>

<script>
  import '@evidence-dev/tailwind/fonts.css';
  import '../app.css';
  import { EvidenceDefaultLayout } from '@evidence-dev/core-components';
  import { onMount } from 'svelte';
  import { inject } from '@vercel/analytics';
  import HubLink from '../components/HubLink.svelte';
  import InstallBanner from '../components/InstallBanner.svelte';

  export let data;

  onMount(() => {
    inject();
    const script = document.createElement('script');
    script.defer = true;
    script.src = 'https://static.cloudflareinsights.com/beacon.min.js';
    script.dataset.cfBeacon = JSON.stringify({ token: '167db4d57c9742e1883b3e1ea858bccc' });
    document.head.appendChild(script);
  });
</script>

<EvidenceDefaultLayout {data} hideBreadcrumbs={true} neverShowQueries={true} hideMenu={true} logo="/header-logo.svg" maxWidth={1440}>
  <div slot="content">
    <slot />
  </div>
</EvidenceDefaultLayout>

<HubLink />
<InstallBanner />

<style>
  :global(body) { background-color: #f5f6f8 !important; overflow-x: hidden; }
  :global(header img[alt="Home"]) { height: 2.5rem; }
  /* line the last filter up with the cards below it */
  :global(.filters .mr-2) { margin-right: 0; }
  /* one page, so there is nothing for Evidence's built-in menu to open */
  :global(header button[aria-label="Menu"]) { display: none; }
</style>
