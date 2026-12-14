export interface NativeReply {
  fields: string[];
  bytes: ArrayBuffer;
}
export const invoke: (op: number, id: string, a: number, b: number, c: number,
  data: ArrayBuffer, paths: string[], directory: string) => Promise<NativeReply>;
export const inspect: (op: number, id: string, value: number) => NativeReply;
