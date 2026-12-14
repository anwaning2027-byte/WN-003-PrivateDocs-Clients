import Foundation
import UIKit
import ImageIO
import UniformTypeIdentifiers
import CoreTransferable

enum AppFiles {
    static let work = FileManager.default.temporaryDirectory.appendingPathComponent("PrivateDocs-v1",isDirectory:true)
    static let session = work.appendingPathComponent(UUID().uuidString,isDirectory:true)
    static func newFile(_ ext:String) throws -> URL {
        try FileManager.default.createDirectory(at:session,withIntermediateDirectories:true)
        return session.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
    }
    static func start() {
        let fm=FileManager.default
        for item in (try? fm.contentsOfDirectory(at:work,includingPropertiesForKeys:nil)) ?? []
          where item != session && UUID(uuidString:item.lastPathComponent) != nil { try? fm.removeItem(at:item) }
    }
    static func snapshot(_ url:URL,caps:Caps) throws -> URL {
        let granted=url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        let attrs=try url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey])
        guard attrs.isRegularFile==true, let length=attrs.fileSize, length <= caps.input else { throw CoreFailure(code:22) }
        let file=try newFile("input")
        let input=try FileHandle(forReadingFrom:url)
        defer { try? input.close() }
        let data=try input.read(upToCount:caps.input+1) ?? Data()
        guard !data.isEmpty, data.count<=caps.input else { throw CoreFailure(code:22) }
        try data.write(to:file,options:.atomic)
        return file
    }
    static func outputFolder(_ label:String) throws -> URL {
        let path=try FileManager.default.url(for:.documentDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            .appendingPathComponent(label,isDirectory:true)
            .appendingPathComponent(UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
        var container=path.deletingLastPathComponent()
        var values=URLResourceValues(); values.isExcludedFromBackup=true
        try container.setResourceValues(values)
        return path
    }
}
struct PickedPhoto: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType:.image) { file in
            PickedPhoto(url:try AppFiles.snapshot(file.file,caps:Kernel.caps()))
        }
    }
}
struct PendingImage {
    let url: URL
    let name: String
    let original: Size
    let systemDecode: Bool
}
enum Imports {
    static func inspect(_ url:URL,name:String) throws -> PendingImage {
        guard let image=CGImageSourceCreateWithURL(url as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary),
              CGImageSourceGetCount(image)==1,
              let raw=CGImageSourceGetType(image) as String?,
              let type=UTType(raw),
              let props=CGImageSourceCopyPropertiesAtIndex(image,0,nil) as? [CFString:Any],
              let w=props[kCGImagePropertyPixelWidth] as? Int, let h=props[kCGImagePropertyPixelHeight] as? Int,
              w>0, h>0, w <= Int(UInt32.max), h <= Int(UInt32.max) else { throw CoreFailure(code:18) }
        let heic=type.conforms(to:.heic)||type.conforms(to:.heif)
        guard heic||type.conforms(to:.jpeg)||type.conforms(to:.png)||type.conforms(to:.webP) else {throw CoreFailure(code:16)}
        let orientation=props[kCGImagePropertyOrientation] as? Int ?? 1
        guard (1...8).contains(orientation) else {throw CoreFailure(code:19)}
        let rotated=orientation>=5
        return PendingImage(url:url,name:name,original:Size(width:rotated ? h:w,height:rotated ? w:h),systemDecode:heic)
    }
    static func rgba(_ pending:PendingImage,_ wanted:Size) throws -> (Data,Size,Bool) {
        guard let src=CGImageSourceCreateWithURL(pending.url as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary),
              let image=CGImageSourceCreateThumbnailAtIndex(src,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:max(wanted.width,wanted.height),
                kCGImageSourceShouldCacheImmediately:true
              ] as CFDictionary), let color=CGColorSpace(name:CGColorSpace.sRGB) else { throw CoreFailure(code:17) }
        let size=Size(width:image.width,height:image.height)
        let caps=try Kernel.caps()
        guard caps.fits(size), size.pixels*4 <= Int64(caps.raw) else { throw CoreFailure(code:22) }
        // The OS decoder applied orientation once; Core Graphics converts to known sRGB.
        var data=Data(count:Int(size.pixels)*4)
        var transparent=false
        try data.withUnsafeMutableBytes { raw in
            guard let base=raw.baseAddress,
                  let ctx=CGContext(data:base,width:size.width,height:size.height,bitsPerComponent:8,
                    bytesPerRow:size.width*4,space:color,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw CoreFailure(code:22)
            }
            ctx.draw(image,in:CGRect(x:0,y:0,width:CGFloat(size.width),height:CGFloat(size.height)))
            let bytes=raw.bindMemory(to:UInt8.self)
            transparent=stride(from:3,to:bytes.count,by:4).contains { bytes[$0] != 255 }
        }
        return (data,size,transparent)
    }
    static func ingest(_ p:PendingImage,wanted:Size?,forMulti:Bool) throws -> (Source,UInt64,UIImage?) {
        let caps=try Kernel.caps(), resize=wanted != nil
        guard wanted.map(caps.fits) ?? caps.fits(p.original) else { throw CoreFailure(code:22) }
        let tuple=try rgba(p,wanted ?? p.original)
        let id:UInt64
        if p.systemDecode||resize { id=try Kernel.open(tuple.0,raw:tuple.1) }
        else { id=try Kernel.open(try Data(contentsOf:p.url,options:.mappedIfSafe)) }
        do {
            let actual=try Kernel.info(id)
            var path=p.url
            // Multi-image ABI consumes encoded files; save the lossless core PNG fallback for adapted imports.
            if forMulti && (p.systemDecode||resize) {
                let job=c1_value(try Kernel.checked(Kernel.call(18,id,a:1,data:try Kernel.json(Plan(encoding:.make("png"))))),1)
                defer { Kernel.release(job) }
                try Kernel.checked(Kernel.call(10,job))
                let result=try Kernel.read(job)
                guard result.bytes.count<=caps.input else {throw CoreFailure(code:22)}
                path=try AppFiles.newFile("png")
                try result.bytes.write(to:path,options:.atomic)
            }
            let thumbnail=try Kernel.original(id).image
            return (Source(name:p.name,url:path,original:p.original,processed:actual,alpha:tuple.2),id,thumbnail)
        } catch {Kernel.release(id);throw error}
    }
}
