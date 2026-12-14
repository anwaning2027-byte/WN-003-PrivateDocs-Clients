import Foundation
import UIKit
import CoreGraphics

struct Size: Codable, Equatable {
    var width: Int
    var height: Int
    var label: String { "\(width) × \(height)" }
    var pixels: Int64 { let r=Int64(width).multipliedReportingOverflow(by:Int64(height));return r.overflow ? Int64.max:r.partialValue }
}
struct Region: Codable, Equatable {
    struct Rect: Codable, Equatable { var left: Int; var top: Int; var right: Int; var bottom: Int }
    struct Effect: Codable, Equatable {
        var kind: String; var color: [Int]?; var block_px: Int?; var radius_px: Int?
        static func make(_ kind: String, tone: [Int] = [38,55,71]) -> Self {
            if kind == "mosaic" { return .init(kind: kind, block_px: 18) }
            if kind == "blur" { return .init(kind: kind, radius_px: 18) }
            return .init(kind: "solid", color: tone)
        }
    }
    var rect: Rect
    var effect: Effect
}
struct Mark: Codable, Equatable {
    var text = "仅限业务核验"; var date: String?; var size_px = 30
    var color = [56,86,112]; var opacity = 102; var placement = "tile"
    var style = "regular"; var angle_degrees = -30; var gap_px: Int? = 42
}
struct Target: Codable, Equatable { var max_kb = 200; var allow_resize = false }
struct Encoding: Codable, Equatable {
    var format: String; var quality: Int?; var matte: [Int]?; var effort: String?
    static func make(_ f: String) -> Self {
        if f == "jpeg" { return .init(format: f, quality: 85, matte: [255,255,255]) }
        return .init(format: f, effort: f == "png" ? "balanced" : nil)
    }
}
struct Plan: Codable, Equatable {
    var version = 2; var output_size: Size?
    var regions: [Region] = []; var watermark: Mark?
    var encoding = Encoding.make("jpeg"); var target: Target?
}
struct Paper: Codable, Equatable {
    var paper = "a4"; var orientation = "portrait"; var margin_points = 24
    var proportion: CGFloat {
        let ratio: CGFloat = paper == "a4" ? 595.28/841.89 : 612/792
        return orientation == "portrait" ? ratio : 1/ratio
    }
}
struct PDFPlan: Encodable {
    struct Page: Encodable { var input_index: Int; var edit: Plan }
    var version = 1; var layout: Paper; var pages: [Page]
}
struct Caps {
    let edge: Int; let pixels: Int64; let input: Int; let raw: Int; let items: Int; let pdf: Int
    func fits(_ s: Size) -> Bool { s.width > 0 && s.height > 0 && max(s.width, s.height) <= edge && s.pixels <= pixels }
    func legal(_ s: Size, factor: Double = 1) -> Size {
        let scale = min(1, Double(edge)/Double(max(s.width,s.height)),
                        sqrt(Double(pixels)/Double(s.pixels))) * factor
        return Size(width:max(1,Int(Double(s.width)*scale)),height:max(1,Int(Double(s.height)*scale)))
    }
}
struct Source: Identifiable {
    var id = UUID(); var name: String; var url: URL; var original: Size; var processed: Size; var alpha: Bool
}
struct Page: Identifiable {
    let id: UUID; var source: Source; var plan: Plan; var thumbnail: UIImage?
}
struct Payload {
    let format: Int; let size: Size; let count: Int; let pages: Int; let bytes: Data
    var ext: String { [1:"png",2:"jpg",3:"webp",5:"pdf"][format] ?? "rgba" }
    var image: UIImage? {
        guard format == 4 else { return UIImage(data: bytes) }
        guard size.width > 0, size.height > 0, size.pixels <= Int64(Int.max/4),
              bytes.count == Int(size.pixels)*4,
              let provider = CGDataProvider(data: bytes as CFData),
              let color = CGColorSpace(name: CGColorSpace.sRGB),
              let cg = CGImage(width:size.width,height:size.height,bitsPerComponent:8,bitsPerPixel:32,
                bytesPerRow:size.width*4,space:color,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
                provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return nil }
        return UIImage(cgImage:cg)
    }
}
struct CoreFailure: LocalizedError {
    let code: Int
    var errorDescription: String? {
        switch code {
        case 3: return "有处理任务正在运行，请稍后重试。"
        case 16,17: return "不支持此图片格式，请重新选择静态图片。"
        case 18,19: return "图片损坏或方向无法读取，请重新选择。"
        case 20,21: return "不支持此色彩配置，未生成副本。"
        case 22,35,36: return "超过输入、内存或输出上限。未生成合格副本。"
        case 26: return "水印含当前字体无法显示的字符，请修改后重试。"
        case 27: return "当前画面容不下水印，请缩短文字或调小字号。"
        case 28: return "任务已取消。"
        case 29,30: return "文件生成或校验失败，未交付副本。"
        case 31,32: return "无法达到目标大小。可修改目标或明确允许等比缩小。"
        case 33: return "暂时无法读取系统提供的图片，请重选或等待下载。"
        case 34: return "保存副本失败。请检查保存位置及空间。"
        default: return "处理未完成。请核对参数后重试。"
        }
    }
}
struct ProgressState { var state = 0; var phase = 0; var completed = 0; var total = 0; var code = 0 }
struct BatchLine: Identifiable {
    var id: UUID { source.id }; var source: Source; var outcome = 0; var error = 0; var saved: URL?
}
func civilDate() -> String {
    let c = Calendar(identifier: .gregorian).dateComponents([.year,.month,.day], from: Date())
    return String(format:"%04d-%02d-%02d",c.year ?? 2026,c.month ?? 1,c.day ?? 1)
}
func decimalBytes(_ bytes: Int) -> String {
    bytes >= 1_000_000 ? String(format:"%.2f MB",Double(bytes)/1_000_000) :
      String(format:"%.1f KB",Double(bytes)/1000)
}
