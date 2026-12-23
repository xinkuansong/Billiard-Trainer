# 动作详情与精讲的英文长标题

[修复前的原图](../../../output/i18n-20261213/wave14/review-zdgs/catalog-expanded-detail-en.png)里 Straight Strokes to a Corner Pocket 的最后一个词只剩 P…。控件树和上一屏的卡片都能读完整，但详情没有第二处展示完整名称。

按当前 17 pt 半粗体标题的字形实宽判断。以 375 pt 宽的紧凑手机为参照，左右各留 96 pt 给系统返回、收藏和边距。超过 183 pt 的已译英文名移到可滚动正文，允许换行。导航栏使用已有的 Drill details 或 Guide，保留两项既有精讲短名。读屏仍读完整名称，旋转不改变标题是否占位。简中、繁中、旧记录与缺译回退不受这次英文调整影响。

[控件调用扫描](../../../output/i18n-20261213/wave64/458D/display.log)未发现未归类入口。[离线复测](../../../output/i18n-20261213/wave64/458D/offline.log)335 项通过。实测从英文搜索进入 c009、繁中同一动作、英文名最长的 c030，逐屏确认标题、目标袋、精讲可达及返回。

## 复测

[ZDGU · 九组原图和控件树](../../../output/i18n-20261213/wave14/review-zdgu/index.html)使用 91cfc9ddc10c、iPhone 17 Pro、iOS 26.2 模拟器。UI 用例通过，无跳过。逐张审图确认两条英文长标题在搜索结果卡换行，详情桌面下和精讲第一段前均显示完整名称。导航栏改为 Drill details 和 Guide，原生返回键只有箭头，详情保留收藏按钮。繁中「底袋直線出桿」沿用短名称。输入框保留系统横向编辑行为，未把搜索输入框当作完整标题。

- [原图末词 P…](../../../output/i18n-20261213/wave14/review-zdgs/catalog-expanded-detail-en.png) → [修复后 Pocket](../../../output/i18n-20261213/wave14/review-zdgu/catalog-expanded-detail-en.png) → [精讲](../../../output/i18n-20261213/wave14/review-zdgu/catalog-expanded-guide-en.png)。
- [分离角走位详情](../../../output/i18n-20261213/wave14/review-zdgu/catalog-expanded-detail-longest.png) → [精讲](../../../output/i18n-20261213/wave14/review-zdgu/catalog-expanded-guide-longest.png)。全库英文名最长的 Playing Position with Separation Angles 共 39 个字符。详情横桌下方中袋与竖图右侧中袋指向同一目标。
- 这次常规尺寸、默认字号的结果没有替代小屏、辅助字号或实际读屏。
