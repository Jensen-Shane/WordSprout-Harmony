import { promptAction } from '@kit.ArkUI';

export const COLOR_BG: string = '#F6F8F4';
export const COLOR_SURFACE: string = '#FFFFFF';
export const COLOR_SOFT: string = '#EEF4EF';
export const COLOR_SOFT_2: string = '#E3ECE6';
export const COLOR_PRIMARY: string = '#2F6B55';
export const COLOR_PRIMARY_DARK: string = '#255243';
export const COLOR_PRIMARY_SOFT: string = '#DCEBE2';
export const COLOR_TEXT: string = '#1B2420';
export const COLOR_TEXT_SECONDARY: string = '#64746C';
export const COLOR_MUTED: string = '#8C9A93';
export const COLOR_BORDER: string = '#E1EAE4';
export const COLOR_DANGER: string = '#B3261E';
export const COLOR_DANGER_SOFT: string = '#FBE8E6';
export const COLOR_AMBER: string = '#8A5A00';
export const COLOR_AMBER_SOFT: string = '#FAF0DC';
export const COLOR_DISABLED: string = '#AEC1B7';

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
      .fontColor(COLOR_SURFACE)
      .height(this.heightVp)
      .width(this.fullWidth ? '100%' : 'auto')
      .padding({ left: this.compact ? 14 : 22, right: this.compact ? 14 : 22 })
      .backgroundColor(this.usable ? (this.danger ? COLOR_DANGER : COLOR_PRIMARY) : COLOR_DISABLED)
      .borderRadius(16)
      .shadow({
        radius: 14,
        color: this.usable ? (this.danger ? '#33B3261E' : '#382F6B55') : '#00000000',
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
      .fontColor(this.danger ? COLOR_DANGER : COLOR_PRIMARY)
      .height(this.heightVp)
      .width(this.fullWidth ? '100%' : 'auto')
      .padding({ left: this.compact ? 12 : 18, right: this.compact ? 12 : 18 })
      .backgroundColor(this.danger ? COLOR_DANGER_SOFT : COLOR_SOFT)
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
  @Prop label: string = '';
  @Prop selected: boolean = false;
  onTap: () => void = () => {};

  build() {
    Text(this.label)
      .fontSize(14)
      .fontWeight(this.selected ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(this.selected ? COLOR_PRIMARY_DARK : COLOR_TEXT_SECONDARY)
      .backgroundColor(this.selected ? COLOR_PRIMARY_SOFT : COLOR_SOFT)
      .borderRadius(20)
      .border({
        width: this.selected ? 1 : 0,
        color: this.selected ? COLOR_PRIMARY : COLOR_SOFT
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
        .fontColor(COLOR_PRIMARY)
        .width(64)
        .height(64)
        .textAlign(TextAlign.Center)
        .backgroundColor(COLOR_PRIMARY_SOFT)
        .borderRadius(22)
      Text(this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(COLOR_TEXT)
        .margin({ top: 18 })
      Text(this.body)
        .fontSize(14)
        .lineHeight(22)
        .fontColor(COLOR_TEXT_SECONDARY)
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
  @Prop ratio: number = 0;
  @Prop barHeight: number = 6;

  build() {
    Stack({ alignContent: Alignment.Start }) {
      Row()
        .width('100%')
        .height(this.barHeight)
        .backgroundColor(COLOR_SOFT_2)
        .borderRadius(this.barHeight / 2)
      Row()
        .width(`${Math.max(0, Math.min(100, this.ratio * 100))}%`)
        .height(this.barHeight)
        .backgroundColor(COLOR_PRIMARY)
        .borderRadius(this.barHeight / 2)
        .animation({ duration: 420, curve: Curve.EaseOut })
    }
    .width('100%')
    .height(this.barHeight)
  }
}

/**
 * 全屏柔光背景：浅色渐变底 + 三团低饱和径向光晕，
 * 作为所有页面的共享底层，让悬浮玻璃页签和透明页面形成沉浸光感。
 */
@Component
export struct AmbientBackdrop {
  build() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 162,
          colors: [['#F8FBF6', 0.0], ['#EEF6EF', 0.5], ['#F6F9F2', 1.0]]
        })

      Stack({ alignContent: Alignment.TopEnd }) {
        Column()
          .width(320)
          .height(320)
          .radialGradient({
            center: ['50%', '50%'],
            radius: 160,
            colors: [['#9979CFAE', 0.0], ['#4D79CFAE', 0.5], ['#0079CFAE', 1.0]]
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
            colors: [['#80F0D4A2', 0.0], ['#33F0D4A2', 0.55], ['#00F0D4A2', 1.0]]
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
            colors: [['#8C8FD5C2', 0.0], ['#408FD5C2', 0.5], ['#008FD5C2', 1.0]]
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
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop rightText: string = '';

  build() {
    Row() {
      Column() {
        Text(this.title)
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor(COLOR_TEXT)
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(13)
            .fontColor(COLOR_TEXT_SECONDARY)
            .margin({ top: 4 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.rightText.length > 0) {
        Text(this.rightText)
          .fontSize(13)
          .fontColor(COLOR_TEXT_SECONDARY)
          .margin({ left: 12 })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}
