# 原生测试前设备状态记录

正式功能r3执行后，自定义启动等待脚本留下了本轮自己启动的iPhone13。第一次原生测试入口因此按fleet规则拒绝：`Core device is running; wait for review to finish or choose another coverage role.`。该次未开始测试、未生成native.xcresult。

确认正式测试进程已退出后，在共享生命周期独占租约内关闭本轮自己启动的同一设备，未清除数据、未触碰其他设备。后续run_validation.py复用现有`scripts/spatial-quiz/with-booted.py`：在租约内启动并等待bootstatus，最后关闭自己启动的设备。再次从fleet入口运行原生测试。
