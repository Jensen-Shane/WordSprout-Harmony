import { promptAction } from '@kit.ArkUI';
import { colorsFor } from '../theme/Theme';

export function showToast(message: string): void {
  try {
    promptAction.showToast({ message: message, duration: 2500 });
  } catch (e) {
    // ignore
  }
}

export function widthOf(value: Length): number {
  const n = Number(value);
  if (isNaN(n) || n < 0) {
    return 0;
  }
  return n;
}

@Component
export struct PrimaryButton {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop label: string = '';
  @Prop usable: boolean = true;
  @Prop heightVp: number = 48;
  @Prop danger: boolean = false;
  @Prop compact: boolean = false;
  @Prop fullWidth: boolean = false;
  onTap: () => void = () => {};

  build() {
    Button(this.label)
      .type(ButtonType.Normal)
      .fontSize(this.compact ? 14 : 16)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.usable ? colorsFor(this.themeKey).onPrimary : colorsFor(this.themeKey).textSecondary)
      .height(this.heightVp)
      .width(this.fullWidth ? '100%' : 'auto')
      .padding({ left: this.compact ? 14 : 22, right: this.compact ? 14 : 22 })
      .backgroundColor(this.usable ? (this.danger ? colorsFor(this.themeKey).dangerFill : colorsFor(this.themeKey).primaryFill) : colorsFor(this.themeKey).disabled)
      .borderRadius(16)
      .shadow({
        radius: 14,
        color: this.usable ? (this.danger ? colorsFor(this.themeKey).dangerButtonShadow : colorsFor(this.themeKey).buttonShadow) : '#00000000',
        offsetX: 0,
        offsetY: 5
      })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .enabled(this.usable)
      .onClick(() => {
        this.onTap();
      })
  }
}

@Component
export struct GhostButton {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop label: string = '';
  @Prop usable: boolean = true;
  @Prop heightVp: number = 44;
  @Prop danger: boolean = false;
  @Prop compact: boolean = false;
  @Prop fullWidth: boolean = false;
  onTap: () => void = () => {};

  build() {
    Button(this.label)
      .type(ButtonType.Normal)
      .fontSize(this.compact ? 13 : 15)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.danger ? colorsFor(this.themeKey).danger : colorsFor(this.themeKey).primary)
      .height(this.heightVp)
      .width(this.fullWidth ? '100%' : 'auto')
      .padding({ left: this.compact ? 12 : 18, right: this.compact ? 12 : 18 })
      .backgroundColor(this.danger ? colorsFor(this.themeKey).dangerSoft : colorsFor(this.themeKey).soft)
      .borderRadius(14)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .enabled(this.usable)
      .opacity(this.usable ? 1 : 0.5)
      .onClick(() => {
        this.onTap();
      })
  }
}

@Component
export struct ChipButton {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop label: string = '';
  @Prop selected: boolean = false;
  onTap: () => void = () => {};

  build() {
    Text(this.label)
      .fontSize(14)
      .fontWeight(this.selected ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(this.selected ? colorsFor(this.themeKey).primaryDark : colorsFor(this.themeKey).textSecondary)
      .backgroundColor(this.selected ? colorsFor(this.themeKey).primarySoft : colorsFor(this.themeKey).soft)
      .borderRadius(20)
      .border({
        width: this.selected ? 1 : 0,
        color: this.selected ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).soft
      })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .animation({ duration: 180, curve: Curve.EaseOut })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.onTap();
      })
  }
}

@Component
export struct EmptyStateView {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop iconText: string = '词';
  @Prop title: string = '';
  @Prop body: string = '';
  @Prop actionLabel: string = '';
  onAction: () => void = () => {};

  build() {
    Column() {
      Text(this.iconText)
        .fontSize(26)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).primary)
        .width(64)
        .height(64)
        .textAlign(TextAlign.Center)
        .backgroundColor(colorsFor(this.themeKey).primarySoft)
        .borderRadius(22)
      Text(this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).text)
        .margin({ top: 18 })
      Text(this.body)
        .fontSize(14)
        .lineHeight(22)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .textAlign(TextAlign.Center)
        .margin({ top: 8 })
        .constraintSize({ maxWidth: 420 })
      if (this.actionLabel.length > 0) {
        PrimaryButton({
          label: this.actionLabel,
          heightVp: 46,
          onTap: () => {
            this.onAction();
          }
        })
          .margin({ top: 20 })
      }
    }
    .width('100%')
    .padding({ left: 24, right: 24, top: 36, bottom: 36 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}

@Component
export struct ProgressLine {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop ratio: number = 0;
  @Prop barHeight: number = 6;

  build() {
    Stack({ alignContent: Alignment.Start }) {
      Row()
        .width('100%')
        .height(this.barHeight)
        .backgroundColor(colorsFor(this.themeKey).soft2)
        .borderRadius(this.barHeight / 2)
      Row()
        .width(`${Math.max(0, Math.min(100, this.ratio * 100))}%`)
        .height(this.barHeight)
        .backgroundColor(colorsFor(this.themeKey).primary)
        .borderRadius(this.barHeight / 2)
        .animation({ duration: 420, curve: Curve.EaseOut })
    }
    .width('100%')
    .height(this.barHeight)
  }
}

/**
 * 全屏柔光背景：低饱和渐变底 + 三团径向光晕，
 * 随主题配色与深浅外观切换，让悬浮玻璃页签和透明页面保持沉浸光感。
 */
@Component
export struct AmbientBackdrop {
  @StorageProp('wsThemeKey') themeKey: string = '';

  build() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 162,
          colors: [[colorsFor(this.themeKey).backdrop1, 0.0], [colorsFor(this.themeKey).backdrop2, 0.5], [colorsFor(this.themeKey).backdrop3, 1.0]]
        })

      Stack({ alignContent: Alignment.TopEnd }) {
        Column()
          .width(320)
          .height(320)
          .radialGradient({
            center: ['50%', '50%'],
            radius: 160,
            colors: [[colorsFor(this.themeKey).glowA1, 0.0], [colorsFor(this.themeKey).glowA2, 0.5], [colorsFor(this.themeKey).glowA3, 1.0]]
          })
          .translate({ x: 96, y: -112 })
      }
      .width('100%')
      .height('100%')

      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width(260)
          .height(260)
          .radialGradient({
            center: ['50%', '50%'],
            radius: 130,
            colors: [[colorsFor(this.themeKey).glowB1, 0.0], [colorsFor(this.themeKey).glowB2, 0.55], [colorsFor(this.themeKey).glowB3, 1.0]]
          })
          .translate({ x: -86, y: -64 })
      }
      .width('100%')
      .height('100%')

      Stack({ alignContent: Alignment.BottomEnd }) {
        Column()
          .width(360)
          .height(360)
          .radialGradient({
            center: ['50%', '50%'],
            radius: 180,
            colors: [[colorsFor(this.themeKey).glowC1, 0.0], [colorsFor(this.themeKey).glowC2, 0.5], [colorsFor(this.themeKey).glowC3, 1.0]]
          })
          .translate({ x: 110, y: 116 })
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}

@Component
export struct PageHeader {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop rightText: string = '';

  build() {
    Row() {
      Column() {
        Text(this.title)
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(13)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 4 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.rightText.length > 0) {
        Text(this.rightText)
          .fontSize(13)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ left: 12 })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}
