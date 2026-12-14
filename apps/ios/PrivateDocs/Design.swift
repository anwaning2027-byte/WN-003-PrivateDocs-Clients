import SwiftUI
import UIKit

struct C1Scenario: Identifiable { let id,name,description,format,tool:String; let watermark:String? }
enum Design {
    private static func tone(_ light:UInt32,_ dark:UInt32)->Color {
        Color(uiColor:UIColor { traits in let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255,alpha:1)
        })
    }
    static let background = tone(0xF4F6F8,0x151C24)
    static let surface = tone(0xFFFFFF,0x222D38)
    static let accent = tone(0x385670,0x416481)
    static let text = tone(0x263747,0xEFF3F7)
    static let muted = tone(0x536678,0xB8C6D3)
    static let warm = tone(0x94612E,0xE4BE89)
    static let selected = tone(0xDDE7EF,0x35434F)
    static let border = tone(0xE1E7ED,0x35434F)
    static let positive = tone(0x3E7954,0x8DC6A3)
    static let negative = tone(0xAC4747,0xF2ABAB)
    static let canvas = tone(0x30353C,0x30353C)
    static let scenarios:[C1Scenario] = [
        C1Scenario(id:"id", name:"证件提交", description:"用途水印 · JPG", format:"jpeg", tool:"watermark", watermark:"仅限证件提交"),
        C1Scenario(id:"job", name:"求职入职", description:"用途水印 · 体积选项", format:"jpeg", tool:"watermark", watermark:"仅限入职办理"),
        C1Scenario(id:"rental", name:"租房材料", description:"租房水印 · JPG", format:"jpeg", tool:"watermark", watermark:"仅限租房使用"),
        C1Scenario(id:"shot", name:"截图分享", description:"优先遮挡 · PNG", format:"png", tool:"mask", watermark:nil),
    ]
}
