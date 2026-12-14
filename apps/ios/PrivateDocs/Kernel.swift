import Foundation

enum Kernel {
    private static let queue = DispatchQueue(label:"online.anwaning.privatedocs.rust", qos:.userInitiated)
    static func onWorker<T>(_ op: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { result in
            queue.async { result.resume(with:Result(catching:op)) }
        }
    }
    static func call(_ op: UInt32, _ id: UInt64 = 0, a: Int = 0, b: Int = 0, c: Int = 0,
                     data: Data = Data(), paths: [String] = [], folder: String? = nil) -> c1_reply {
        let strings = paths.map { strdup($0) }
        defer { strings.forEach { free($0) } }
        let pointers = strings.map { $0.map { UnsafePointer<CChar>($0) } }
        let dest = folder.flatMap { strdup($0) }
        defer { free(dest) }
        return data.withUnsafeBytes { raw in
            pointers.withUnsafeBufferPointer { files in
                c1_call(op,id,UInt32(clamping:a),UInt32(clamping:b),UInt32(clamping:c),
                        raw.bindMemory(to:UInt8.self).baseAddress,raw.count,files.baseAddress,
                        UInt32(clamping:files.count),dest.map { UnsafePointer<CChar>($0) })
            }
        }
    }
    static func value(_ r:c1_reply,_ at:UInt32) -> Int { Int(clamping:c1_value(r,at)) }
    @discardableResult static func checked(_ r:c1_reply) throws -> c1_reply {
        let code=value(r,0)
        if code != 0 { throw CoreFailure(code:code) }
        return r
    }
    static func caps() throws -> Caps {
        let r = try checked(call(0))
        guard value(r,7) >> 16 == 1 else { throw CoreFailure(code:24) }
        return Caps(edge:value(r,1),pixels:Int64(value(r,2)),input:value(r,3),
                    raw:value(r,4),items:value(r,5),pdf:value(r,6))
    }
    static func open(_ data:Data, raw:Size? = nil) throws -> UInt64 {
        let r = try checked(raw.map { call(2,a:$0.width,b:$0.height,c:1,data:data) } ?? call(1,data:data))
        return c1_value(r,1)
    }
    static func info(_ id:UInt64) throws -> Size {
        let r=try checked(call(3,id))
        return Size(width:value(r,2),height:value(r,3))
    }
    static func json<T:Encodable>(_ t:T) throws -> Data { try JSONEncoder().encode(t) }
    static func edit(_ id:UInt64, _ plan:Plan, reset:Bool=false) throws {
        try checked(call(4,id,a:reset ? 1:2,data:try json(plan)))
    }
    static func history(_ id:UInt64,_ undo:Bool) throws { try checked(call(5,id,a:undo ? 1:2)) }
    static func current(_ id:UInt64,_ mode:Int) throws -> UInt64 {
        c1_value(try checked(call(7,id,a:mode,b:mode==1 ? 0:960)),1)
    }
    static func original(_ id:UInt64) throws -> Payload {
        let raw = Plan(encoding:.make("png"))
        let job=c1_value(try checked(call(18,id,a:2,b:960,data:try json(raw))),1)
        defer { release(job) }
        try checked(call(10,job))
        return try read(job)
    }
    static func read(_ job:UInt64,slot:Int=0) throws -> Payload {
        let r=try checked(call(15,job,a:slot)), count=value(r,4)
        guard count>0, count <= (try caps()).pdf else { throw CoreFailure(code:22) }
        var bytes=Data(count:count)
        let rc = bytes.withUnsafeMutableBytes { c1_read(job,UInt32(slot),$0.bindMemory(to:UInt8.self).baseAddress,$0.count) }
        guard rc.code==0, rc.bytes==UInt64(count) else { throw CoreFailure(code:30) }
        return Payload(format:value(r,1),size:Size(width:value(r,2),height:value(r,3)),
                       count:count,pages:value(r,5),bytes:bytes)
    }
    static func progress(_ job:UInt64)->ProgressState {
        guard job != 0 else { return ProgressState() }
        let r=call(13,job)
        return ProgressState(state:value(r,1),phase:value(r,2),completed:value(r,3),total:value(r,4),code:value(r,5))
    }
    static func release(_ id:UInt64){ if id != 0 { _=call(17,id) } }
    static func cancel(_ id:UInt64){ if id != 0 { _=call(14,id) } }
}
