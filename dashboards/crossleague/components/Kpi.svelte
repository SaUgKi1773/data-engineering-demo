<!-- One headline figure with the season before it underneath. -->
<script>
  export let label;
  export let value;
  export let previous = null;   // null hides the comparison
  export let decimals = 0;
  export let suffix = '';
  const show = (v) => (v == null ? '–' : Number(v).toLocaleString('en', { minimumFractionDigits: decimals, maximumFractionDigits: decimals }) + suffix);
  $: change = previous == null || value == null ? null : Number(value) - Number(previous);
  $: flat = change != null && Math.abs(change) < 0.5 / 10 ** decimals;
</script>

<div class="rounded-lg border border-gray-200 bg-white px-4 py-3">
  <div class="text-xs font-medium text-gray-500">{label}</div>
  <div class="mt-1 text-2xl font-semibold tabular-nums text-gray-900">{show(value)}</div>
  <div class="mt-0.5 min-h-4 text-xs tabular-nums text-gray-500">
    {#if change != null}{flat ? '=' : change > 0 ? '▲' : '▼'} previous season {show(previous)}{/if}
  </div>
</div>
