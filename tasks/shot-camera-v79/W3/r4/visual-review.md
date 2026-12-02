# W3 r4 原图审查

2026-11-30，iPhone 17 Pro / iOS 26.2。16张原始PNG逐张实际打开审查；导出来自已校验的原始xcresult副本。8项UI通过，但整轮34/35，三球宿主前置等待失败，不据此关闭W3。

|正式入口|原图|目视结果|
|---|---|---|
|BankPracticeUITests|[bank-v79-after-shot](attachments/D63EF5AF-7707-4E75-8038-81F8CDADCC32.png)|抬高的第三人称，可观察球桌及结果。|
|BankPracticeUITests|[bank-v79-before-shot](attachments/B2D3C02B-0066-4806-92EC-1CCD758B2823.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|DefensePracticeUITests|[defense-v79-after-shot](attachments/15943607-0460-4812-B798-F211CD2C696C.png)|抬高的第三人称，可观察球桌及结果。|
|DefensePracticeUITests|[defense-v79-before-shot](attachments/7B2CA31E-E500-4418-81C3-05CF5F137FF2.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|KBallPracticeUITests|[kBall-v79-after-shot](attachments/63297178-CFB3-4A76-AFC4-5F30810C6BB0.png)|抬高的第三人称，可观察球桌及结果。|
|KBallPracticeUITests|[kBall-v79-before-shot](attachments/5F82A30F-654A-49B9-A657-B88756B3396D.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|KickPracticeUITests|[kick-v79-after-shot](attachments/C3818086-19A7-4E38-8E97-F7ED55306FA4.png)|抬高的第三人称，可观察球桌及结果。|
|KickPracticeUITests|[kick-v79-before-shot](attachments/6C637A18-4227-409E-98CC-BA8D6AA3A57C.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|SeparationPracticeUITests|[separation-v79-after-shot](attachments/BF1D9B7A-527E-4258-B360-867E53628C72.png)|抬高的第三人称，可观察球桌及结果。|
|SeparationPracticeUITests|[separation-v79-before-shot](attachments/52FF7463-2603-402E-8474-88FEFF5CE213.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|SixTrainingUnifiedUITests|[accuracy-v79-after-shot](attachments/653DC877-2255-46F6-AD47-25C1F0012F3D.png)|抬高的第三人称，可观察球桌及结果。|
|SixTrainingUnifiedUITests|[accuracy-v79-before-shot](attachments/194DB28F-F184-45C8-8D12-AE1587797038.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|ThreeBallPracticeUITests|[threeBall-v79-after-shot](attachments/09A45C8F-0FC2-4C54-B508-5B61EF97B393.png)|抬高的第三人称，可观察球桌及结果。|
|ThreeBallPracticeUITests|[threeBall-v79-before-shot](attachments/D3893C47-0847-49ED-8D8E-6D5F643DE54A.png)|低机位第一人称，球杆从画面下方指向当前母球。|
|ThreeBallPracticeUITests|[v79-threeBall-plan-pocket-submitted](attachments/3C2F0B9F-A8B7-4760-9E23-DD6BDA101431.png)|仍是第1/2杆；黄条9号当前目标与杆向居中，未对准下一球红条11号。|
|ThreeBallPracticeUITests|[v79-threeBall-plan-before](attachments/596217CC-84D8-4E10-8A65-2F24869B6BC0.png)|低机位第一人称，球杆从画面下方指向当前母球。|

解球第一人称面向首库，目标可能在镜头外；结果图可见目标球与母球。准度、三球未进指定袋仍起身，判分提示保留。分离角结果33.3分、防守6.4分、K球与翻袋/解球失败反馈均正常显示。

HUD与场馆墙面海报局部叠加是现有背景呈现；本批未改布局/相机几何。这里仅评价前后机位及当前杆身份，不从静态图片断言过渡速度或事件先后；实际时钟断言见tests.log中V79_REAL_CLOCK，连续短录像归W6。
