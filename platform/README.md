# 平台层（platform）

iOS 壳、存档、内购等只留接口。本次不做签名与出包。

## 触觉

`IosShell.play_haptic(kind)`：

| kind | iOS 建议 | 场景 |
| --- | --- | --- |
| light | UIImpactFeedbackStyleLight | 普通出手 |
| soft | UIImpactFeedbackStyleSoft | 治疗 / 非伤状态 / 盖巾 |
| medium | UIImpactFeedbackStyleMedium | 技能关键帧 |
| rigid | UIImpactFeedbackStyleRigid | 实质受击（同拍去重） |
| heavy | UIImpactFeedbackStyleHeavy | 倒下 |
| success / warning | UINotificationFeedback | 胜 / 负结算 |

桌面与 CI 为 no-op（可记日志供单测）。禁止 Android 专用震动 API。真机桥接后置。
