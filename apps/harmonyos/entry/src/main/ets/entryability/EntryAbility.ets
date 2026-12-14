import { AbilityConstant, UIAbility, Want, Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onCreate(_want: Want, _param: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate<boolean>('foreground', true);
    AppStorage.setOrCreate<boolean>('darkMode', this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }
  onConfigurationUpdate(config: Configuration): void {
    AppStorage.setOrCreate<boolean>('darkMode', config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.loadContent('pages/Index');
  }
  onForeground(): void { AppStorage.setOrCreate<boolean>('foreground', true); }
  onBackground(): void { AppStorage.setOrCreate<boolean>('foreground', false); }
}
