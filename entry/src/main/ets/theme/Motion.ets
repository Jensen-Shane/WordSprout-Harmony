import { curves } from '@kit.ArkUI';

/**
 * 词芽统一的鸿蒙动效令牌。
 *
 * 依据 HarmonyOS Design《动效属性》《转场动效》与《通用应用UX体验标准》：
 * - 时长按作用范围分档：颜色 100ms / 小控件 150ms / 局部 200ms / 整页与较大区域 300ms；
 * - 运动曲线按语义分档：标准曲线用于视野内状态变化，减速曲线用于进场，加速曲线用于出场，
 *   手机新建页面使用弹簧曲线；
 * - 所有页面只引用这里的参数，不在页面内各自定义时长和曲线；
 * - 使用系统动画与转场能力，自动遵循系统「过渡动画缩放」设置。
 */
export class MotionDuration {
  /** 仅颜色、描边等简单状态变化 */
  static readonly FEEDBACK: number = 100;
  /** 小范围控件反馈与快速退场 */
  static readonly SMALL: number = 150;
  /** 局部区域出现/消失 */
  static readonly LOCAL: number = 200;
  /** 整页转场与较大区域进场 */
  static readonly LARGE: number = 300;
}

export class MotionCurve {
  /** 标准曲线 cubic-bezier(0.40, 0.00, 0.20, 1.00) */
  static readonly STANDARD: Curve = Curve.FastOutSlowIn;
  /** 减速曲线：从视线中新出现的元素，如弹框、释义、反馈 */
  static readonly ENTER: Curve = Curve.LinearOutSlowIn;
  /** 加速曲线：离开视线的元素 */
  static readonly EXIT: Curve = Curve.FastOutLinearIn;
}

export class Motion {
  static readonly PRESS_BUTTON_SCALE: number = 0.96;
  static readonly PRESS_CARD_SCALE: number = 0.98;

  static pressButton(): ClickEffect {
    return { level: ClickEffectLevel.LIGHT, scale: Motion.PRESS_BUTTON_SCALE };
  }

  static pressCard(): ClickEffect {
    return { level: ClickEffectLevel.LIGHT, scale: Motion.PRESS_CARD_SCALE };
  }

  /** 仅颜色、描边、选中态等变化的统一参数 */
  static color(): AnimateParam {
    return { duration: MotionDuration.FEEDBACK, curve: MotionCurve.STANDARD };
  }

  static standard(duration: number): AnimateParam {
    return { duration: duration, curve: MotionCurve.STANDARD };
  }

  static enter(duration: number = MotionDuration.LOCAL): AnimateParam {
    return { duration: duration, curve: MotionCurve.ENTER };
  }

  static exit(duration: number = MotionDuration.SMALL): AnimateParam {
    return { duration: duration, curve: MotionCurve.EXIT };
  }

  /** 手机新建页面使用的弹簧曲线，近临界阻尼、不过冲回弹 */
  static pageCurve(): ICurve {
    return curves.springMotion(0.4, 0.9);
  }

  /** 同层 Tab 内容切换：淡入淡出 */
  static tabFade(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0).animation(Motion.standard(MotionDuration.LOCAL)),
      TransitionEffect.opacity(0).animation(Motion.standard(MotionDuration.SMALL))
    );
  }

  /** 局部内容出现/消失：淡入上移，退场加速淡出 */
  static reveal(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0)
        .animation(Motion.enter(MotionDuration.LOCAL))
        .combine(TransitionEffect.translate({ y: 8 })),
      TransitionEffect.opacity(0).animation(Motion.exit(MotionDuration.SMALL))
    );
  }

  /** 内容区加载完成后的整体进场 */
  static entry(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0)
        .animation(Motion.enter(MotionDuration.LARGE))
        .combine(TransitionEffect.translate({ y: 12 })),
      TransitionEffect.opacity(0).animation(Motion.exit(MotionDuration.SMALL))
    );
  }

  /** 弹层遮罩 */
  static scrim(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0).animation(Motion.enter(MotionDuration.LOCAL)),
      TransitionEffect.opacity(0).animation(Motion.exit(MotionDuration.SMALL))
    );
  }

  /** 模态面板：淡入、轻微上移与缩放 */
  static modalPanel(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0)
        .animation(Motion.enter(MotionDuration.LOCAL))
        .combine(TransitionEffect.scale({ x: 0.92, y: 0.92 }))
        .combine(TransitionEffect.translate({ y: 16 })),
      TransitionEffect.opacity(0)
        .animation(Motion.exit(MotionDuration.SMALL))
        .combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }))
    );
  }

  /** 整页进入/退出：手机上下位移并使用弹簧曲线；宽屏采用淡入与轻微缩放 */
  static page(wide: boolean): TransitionEffect {
    if (wide) {
      return TransitionEffect.asymmetric(
        TransitionEffect.opacity(0)
          .animation(Motion.enter(MotionDuration.LARGE))
          .combine(TransitionEffect.scale({ x: 0.98, y: 0.98 })),
        TransitionEffect.opacity(0)
          .animation(Motion.exit(MotionDuration.LOCAL))
          .combine(TransitionEffect.scale({ x: 0.98, y: 0.98 }))
      );
    }
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0)
        .animation({ curve: Motion.pageCurve() })
        .combine(TransitionEffect.translate({ y: 28 })),
      TransitionEffect.opacity(0)
        .animation(Motion.exit(MotionDuration.LOCAL))
        .combine(TransitionEffect.translate({ y: 12 }))
    );
  }

  /** 上下级页面左右推入/返回：forward 为进入下一级 */
  static pane(forward: boolean): TransitionEffect {
    const inX: number = forward ? 28 : -28;
    const outX: number = forward ? -16 : 16;
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0)
        .animation(Motion.enter(MotionDuration.LARGE))
        .combine(TransitionEffect.translate({ x: inX })),
      TransitionEffect.opacity(0)
        .animation(Motion.exit(MotionDuration.LOCAL))
        .combine(TransitionEffect.translate({ x: outX }))
    );
  }

  /** 总结卡片等大面积卡片进场 */
  static cardEntry(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.opacity(0)
        .animation(Motion.enter(MotionDuration.LARGE))
        .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 })),
      TransitionEffect.opacity(0)
        .animation(Motion.exit(MotionDuration.LOCAL))
        .combine(TransitionEffect.scale({ x: 0.97, y: 0.97 }))
    );
  }
}
