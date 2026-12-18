export const PRIVACY_POLICY_VERSION: string = '2026-12-17';

export class PrivacyPolicySection {
  title: string;
  content: string;

  constructor(title: string, content: string) {
    this.title = title;
    this.content = content;
  }
}

// 本文与官网 2026-12-17 生效的隐私声明同步，随应用离线提供。
export const PRIVACY_POLICY_SECTIONS: PrivacyPolicySection[] = [
  new PrivacyPolicySection('适用范围与生效日期',
    '本声明由晚宁提供，自 2026 年 12 月 17 日起生效。适用于隐私与文档处理工具（WN-003）正式发行的 Android 版，以及 HarmonyOS NEXT 手机和平板版。iOS 版暂不纳入本声明。'),
  new PrivacyPolicySection('两端的权限与文件授权',
    'Android 版（online.anwaning.privatedocs）的正式发行包声明并请求 1 项 AndroidX 签名级权限 online.anwaning.privatedocs.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION，用于保护非导出的动态广播接收器。这项权限无需用户在系统界面授予。发行包未声明网络、相机、麦克风、定位或广泛读取设备照片和文件的权限。\n\nHarmonyOS NEXT 版（online.anwaning.privatedocs.native）的手机和平板正式发行包均为零项应用权限声明。您主动通过系统照片选择器或文件选择器选中内容后，应用凭系统提供的临时授权读取所选项目。您确认保存位置后，应用凭系统提供的写入授权保存副本。应用不会因此获得浏览整个相册或存储空间的权限。\n\nAndroid 版也通过系统照片或文件选择界面取得您选中项目的访问授权，并通过系统保存界面写入所选位置。两端的访问范围和有效期由系统管理。您可以取消选择、保存或分享。'),
  new PrivacyPolicySection('在设备上处理文件',
    '应用在设备上读取、预览和处理您选择的图片，生成图片或 PDF 输出副本。应用不修改源文件，也不向晚宁的服务器上传源文件、处理内容或输出副本。应用无需账号，不含广告或遥测。若您选中的文件由云盘等存储服务提供，下载或同步由系统与该服务按您的设置处理。'),
  new PrivacyPolicySection('缓存、保存与清理',
    '导入的工作副本、部分预览中间文件和待分享的单项副本可能暂存在应用缓存中。Android 版在初始化时清理工作缓存及分享缓存中的旧文件。HarmonyOS NEXT 版在初始化时尝试清理会话缓存中的旧临时文件，并在预览 PDF 等操作结束后尝试删除相应的临时文件。临时文件可能在异常退出后留到下次初始化。您也可使用系统提供的清理缓存功能。\n\n单项输出由您通过系统保存界面选定保存位置。批量输出存入应用私有文件目录下独立的批次文件夹，取消任务后已经保存的副本仍会保留。清理缓存不会清除已保存的输出。您可以通过系统清除应用数据或卸载应用来清理应用私有数据。保存到外部位置、同步到存储服务或已被接收方保存的副本，需要在实际保存位置分别删除。'),
  new PrivacyPolicySection('系统分享',
    '您主动选择「系统分享」时，Android 版通过系统分享面板向您选定的接收应用临时授予该副本的读取权限。HarmonyOS NEXT 版通过系统分享面板交付您选择分享的副本。接收方如何保存、同步或转发该文件，取决于您选择的接收应用、服务及其设置。您可以在系统分享面板取消操作。'),
  new PrivacyPolicySection('您的隐私权利',
    '您可在设备上查看、复制、修改或删除自己保存的文件，也可通过取消选择或分享来决定是否提供访问。晚宁无法远程访问或删除您设备上的本地文件。如需查阅、复制、更正或删除您主动提交给晚宁的个人信息，或对本声明有疑问，可使用下方邮箱联系。晚宁会使用处理请求所需的联系信息和请求内容答复您。来信时请避免附上原始证件、未脱敏的截图或无关个人资料。\n\n隐私咨询与技术支持：anwaning2027@gmail.com'),
  new PrivacyPolicySection('线上共创',
    '官网共创讨论为公开内容。请勿在公开讨论中提交真实证件、个人文件或未经脱敏的截图。')
];
