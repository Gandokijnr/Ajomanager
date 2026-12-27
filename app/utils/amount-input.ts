export function formatAmountInput(value: string): string {
  const raw = value.replace(/,/g, '').replace(/[^\d.]/g, '');
  if (!raw) return '';

  const decimalIndex = raw.indexOf('.');
  const hasDecimal = decimalIndex >= 0;
  let whole = hasDecimal ? raw.slice(0, decimalIndex) : raw;
  const fraction = hasDecimal
    ? raw.slice(decimalIndex + 1).replace(/\./g, '').slice(0, 2)
    : '';

  whole = whole.replace(/^0+(?=\d)/, '');
  if (!whole && hasDecimal) whole = '0';
  const groupedWhole = whole.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return hasDecimal ? `${groupedWhole}.${fraction}` : groupedWhole;
}

export function parseAmountInput(value: string): number | null {
  const raw = value.replace(/,/g, '').trim();
  if (!raw || raw === '.') return null;
  const amount = Number(raw);
  return Number.isFinite(amount) ? amount : null;
}

export function formatAmountValue(value: number | null | undefined): string {
  if (value == null || !Number.isFinite(Number(value))) return '';
  return Number(value).toLocaleString('en-US', {
    useGrouping: true,
    maximumFractionDigits: 2,
  });
}
