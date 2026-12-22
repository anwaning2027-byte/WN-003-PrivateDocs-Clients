export const PRIVACY_POLICY_VERSION: string = '2026-12-22';

export class PrivacyPolicySection {
  title: string;
  content: string;

  constructor(title: string, content: string) {
    this.title = title;
    this.content = content;
  }
}

export const PRIVACY_POLICY_SECTIONS: PrivacyPolicySection[] = [
  new PrivacyPolicySection('适用范围与开发者',
    '本政策于 2026 年 12 月 22 日修订，适用于「隐私文档」HarmonyOS NEXT 手机和平板版，由个人开发者（署名「晚宁」）提供。'),
  new PrivacyPolicySection('您的选择',
    '首次使用或政策版本更新时，您可先离线阅读全文。选择「不同意」可退出或重新查看，应用不会进入工作台。选择同意后，仅在本机偏好设置记录您同意的政策版本，用于下次启动判断。您可在关于页重读，或在系统中清除应用数据来重置选择。清除前请先另存需要保留的副本。'),
  new PrivacyPolicySection('系统选择器与权限',
    '本应用未声明应用权限，不申请网络、相机、定位或浏览整个相册的权限。只有在您使用系统相册或文件选择器选定图片后，应用才凭系统授予的访问权读取所选文件。您可以取消选择。授权范围和期限由系统管理。云盘内容的下载或同步由系统与相应服务按您的设置处理。'),
  new PrivacyPolicySection('本机处理与临时文件',
    '应用在设备上读取、预览和处理所选图片，生成图片或 PDF 副本，不改写原图，不向开发者上传图片或结果。无需注册，无广告或遥测。工作副本、预览和待分享文件可能暂存在应用缓存。应用在初始化时尝试清理旧会话缓存，并在预览 PDF 后尝试清理临时文件。异常退出可能留下缓存，可在系统设置中清理。'),
  new PrivacyPolicySection('保存、分享与删除',
    '单项保存由您选择位置并通过系统授权写入。批量输出存入应用私有目录下的批次文件夹，取消后已保存项保留。清除应用数据或卸载将清理应用私有数据。清理缓存不会删除已保存的输出。\n\n您可取消保存或分享。您选择系统分享后，系统将副本交给您选定的应用，后续使用由接收方及其设置决定。已另存、同步或交付的副本需在相应位置另行删除。'),
  new PrivacyPolicySection('联系与权利',
    '您可在本机查阅、复制、更正或删除文件。开发者无法远程操作这些文件。长按复制邮箱可在本机复制联系地址。主动打开项目页将跳转外部浏览器，网站的访问受其自身政策约束。\n\n如需咨询、撤回同意或查阅、更正、删除主动提交的信息，请联系 anwaning2027@gmail.com。开发者仅使用必要的联系信息和来信内容处理请求，请勿附上原始证件或未脱敏截图。')
];
