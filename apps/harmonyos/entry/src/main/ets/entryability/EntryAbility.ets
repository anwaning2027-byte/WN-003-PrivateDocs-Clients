import { AbilityConstant, UIAbility, Want, Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import { Store } from '../Store';
import { window, display } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  private foldChanged = (state:display.FoldStatus):void=>{
    AppStorage.setOrCreate<boolean>('halfFold',state===display.FoldStatus.FOLD_STATUS_HALF_FOLDED);
  };
  onCreate(_want: Want, _param: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate<Store>('sessionStore',new Store());
    AppStorage.setOrCreate<boolean>('foreground', true);
    try{
      if(display.isFoldable()){
        this.foldChanged(display.getFoldStatus());
        display.on('foldStatusChange',this.foldChanged);
      }
    }catch(_e){AppStorage.setOrCreate<boolean>('halfFold',false);}
    AppStorage.setOrCreate<boolean>('darkMode', this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }
  onConfigurationUpdate(config: Configuration): void {
    AppStorage.setOrCreate<boolean>('darkMode', config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }
  onWindowStageCreate(stage: window.WindowStage): void {
    try{stage.getMainWindowSync().setWindowLayoutFullScreen(false).catch(()=>{});}catch(_e){}
    stage.loadContent('pages/Index');
  }
  onDestroy(): void {
    try{display.off('foldStatusChange',this.foldChanged);}catch(_e){}
    AppStorage.get<Store>('sessionStore')?.dispose();
    AppStorage.delete('sessionStore');
  }
  onForeground(): void { AppStorage.setOrCreate<boolean>('foreground', true); }
  onBackground(): void { AppStorage.setOrCreate<boolean>('foreground', false); }
}
