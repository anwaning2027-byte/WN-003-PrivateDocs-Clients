import { CoreError } from './Domain';

export function orientationValue(raw: string): number {
  const value=raw.trim().toLowerCase();
  if (value==='0'||value==='unknown value 0') return 1;
  if (/^[1-8]$/.test(value)) return Number(value);
  const names=['top-left','top-right','bottom-right','bottom-left','left-top','right-top','right-bottom','left-bottom'];
  const index=names.indexOf(value);
  if (index>=0) return index+1;
  throw new CoreError(19);
}
