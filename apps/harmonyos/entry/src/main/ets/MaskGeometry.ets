import { RectPx, Region, Size } from './Domain';

export const maskHandles: string[] = ['nw','n','ne','w','e','sw','s','se'];

export function edgeAnchor(r: RectPx, edge: string, horizontal: boolean): number {
  if (horizontal) return edge.includes('w') ? r.left : edge.includes('e') ? r.right : (r.left+r.right)/2;
  return edge.includes('n') ? r.top : edge.includes('s') ? r.bottom : (r.top+r.bottom)/2;
}

export class MaskTarget {
  index: number;
  edge: string;

  constructor(index: number, edge: string) {
    this.index = index;
    this.edge = edge;
  }
}

export function hitMask(regions: Region[], selected: number, x: number, y: number, scale: number): MaskTarget | undefined {
  const selectedRect = regions[selected]?.rect;
  if (selectedRect) {
    // Leave the centre of small selections draggable even when handle hit areas overlap.
    const cx=(selectedRect.left+selectedRect.right)/2,cy=(selectedRect.top+selectedRect.bottom)/2;
    if(Math.abs(x-cx)<(selectedRect.right-selectedRect.left)*0.2 &&
       Math.abs(y-cy)<(selectedRect.bottom-selectedRect.top)*0.2)return new MaskTarget(selected,'move');
    let closest = '';
    let bestDistance = Infinity;
    for (const edge of maskHandles) {
      const dx = Math.abs(x-edgeAnchor(selectedRect,edge,true))*scale;
      const dy = Math.abs(y-edgeAnchor(selectedRect,edge,false))*scale;
      const distance = dx*dx+dy*dy;
      if (dx<=14 && dy<=14 && distance<bestDistance) {
        closest=edge; bestDistance=distance;
      }
    }
    if (closest) return new MaskTarget(selected,closest);
  }
  for (let i=regions.length-1; i>=0; i--) {
    const r=regions[i].rect;
    if (x>=r.left && x<=r.right && y>=r.top && y<=r.bottom) return new MaskTarget(i,'move');
  }
  return undefined;
}

export function changeMask(r: RectPx, source: Size, edge: string, xVp: number, yVp: number, scale: number): RectPx {
  const dx=Math.round(xVp/scale), dy=Math.round(yVp/scale);
  if (edge==='move') {
    const w=r.right-r.left, h=r.bottom-r.top;
    const left=Math.max(0,Math.min(source.width-w,r.left+dx));
    const top=Math.max(0,Math.min(source.height-h,r.top+dy));
    return new RectPx(left,top,left+w,top+h);
  }
  return new RectPx(
    edge.includes('w') ? Math.max(0,Math.min(r.right-1,r.left+dx)) : r.left,
    edge.includes('n') ? Math.max(0,Math.min(r.bottom-1,r.top+dy)) : r.top,
    edge.includes('e') ? Math.min(source.width,Math.max(r.left+1,r.right+dx)) : r.right,
    edge.includes('s') ? Math.min(source.height,Math.max(r.top+1,r.bottom+dy)) : r.bottom);
}
