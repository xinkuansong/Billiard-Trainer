# BilliardTrainer — Build Scripts
# Usage: make <target>
# Run from project root: cd scripts && make help
#        or from root:   make -f scripts/Makefile help

SCHEME       ?= CuePhys
SIM_DEVICE   ?= iPhone 17 Pro
TEST_DESTINATION ?= platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest
TEST_CODE_COVERAGE ?= YES
# Explicit overrides for device diagnostics; ordinary tests retain Debug defaults.
TEST_BUILD_SETTINGS ?=
# Build diagnostic test bundles without starting a device workload.
TEST_ACTION ?= test
TEST_CONFIGURATION ?= Debug
ONLY_TESTING ?=
PROJECT_ROOT := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))/..
BUILD_DIR    := $(PROJECT_ROOT)/build
DERIVED_DATA := $(BUILD_DIR)/DerivedData
TEST_LOG     := $(BUILD_DIR)/test-results.log
TEST_JUNIT   ?= $(BUILD_DIR)/test-results.xml
TEST_RESULT_BUNDLE ?=
TEST_TASK ?= local-test
TEST_KEEP_REASON ?=
LOCAL_TEST_LIFECYCLE := python3 "$(PROJECT_ROOT)/scripts/local_test_lifecycle.py"
SIM_LIFECYCLE := python3 "$(PROJECT_ROOT)/scripts/simulator_lifecycle.py"
SIM_TEST_GUARD = $(if $(filter test test-without-building,$(TEST_ACTION)),$(SIM_LIFECYCLE) run --task make-test --destination "$(TEST_DESTINATION)" --,)
TEST_SELECTOR := $(if $(strip $(ONLY_TESTING)),'-only-testing:$(strip $(ONLY_TESTING))',)
ARCHIVE_PATH := $(BUILD_DIR)/CuePhys.xcarchive
EXPORT_PATH  := $(BUILD_DIR)/export
SCREENSHOTS  := $(BUILD_DIR)/screenshots
WORKSPACE    := $(PROJECT_ROOT)/CuePhys.xcworkspace
XCODEPROJ    := $(PROJECT_ROOT)/CuePhys.xcodeproj

# 优先使用 .xcworkspace（CocoaPods / 微信SDK）；否则用 .xcodeproj
ifeq ($(wildcard $(WORKSPACE)),)
  PROJECT_FLAG := -project $(XCODEPROJ)
else
  PROJECT_FLAG := -workspace $(WORKSPACE)
endif

# 烘焙 / 出片 runner 门（问题集合 v29 W1，真源 CuePhysTests/BakeRunnerGate.swift）：
# 这些 runner 会长跑全量物理并写 git 跟踪的资源，故默认在常规测试里 XCTSkip。
# 标志文件是确定性生效的一路：实测 `TEST_RUNNER_XXX=1` 传不进宿主 App 内的单测进程
# （与本仓 PositionPlaySequenceExportRunnerTests 早年的记录一致），环境变量仅在
# 从 Xcode 用 scheme 环境变量运行时生效，这里一并传只是留作文档。
BAKE_GATE_ENV  := TEST_RUNNER_QIUJI_RUN_BAKE_RUNNERS=1
BAKE_GATE_FLAG := $(BUILD_DIR)/.run-bake-runners

.DEFAULT_GOAL := help

.PHONY: verify-training-bank
verify-training-bank:
	@python3 "$(PROJECT_ROOT)/scripts/training-question-bank/bank.py" verify

# ────────────────────────────────────────────
# 帮助
# ────────────────────────────────────────────
.PHONY: help
help:
	@echo ""
	@echo "台球训练伴侣 — 构建脚本"
	@echo "────────────────────────────────────"
	@echo "  make xcodegen     重新生成 Xcode 工程（folder refs 原生生成，无需补丁）"
	@echo "  make build        Debug 构建（仅验证编译，不安装/启动）"
	@echo "  make run          Debug 构建 + 安装 + 在模拟器启动（默认解锁 Pro；PREMIUM=0 看免费档）"
	@echo "  make test         运行所有 XCTest"
	@echo "  make position-export  走位序列 JSON → 静帧 + 2D mp4（源 content/position_play/sequences/）"
	@echo "  make position-export-stills  只重渲静帧（修开局图等，保留既有 mp4）"
	@echo "  make thumbnails   动作库缩略图烘焙（Resources/DrillThumbnails/；烘焙 runner 不随 make test 跑）"
	@echo "  make tryout-sync  同步 drill 序列到 App Bundle 试打球形（Resources/DrillBoards/）"
	@echo "  make tutorial-figures  精讲配图发布（PNG 母版 → HEIC 打包目录 Resources/TutorialFigures/）"
	@echo "  make verify-tutorials  内容不变量全量校验（C1–C4 + I5/I6a/I6b/I7/I8/I9/I10/I11/I12/I13）"
	@echo "  make verify-gate  门禁模式校验（pre-push 入口；含 I6a/I6b 剂量口径、I11 计划校验、I12 六轴 load、I13 排课规则、配图发布新鲜度与 DTO↔后端 schema 双端对齐）"
	@echo "  make invariant-selftest  不变量检查自测（构造性用例证明每项真会报错）"
	@echo "  make verify-doc-size  进度文档体积门禁（PROGRESS.md / hub 状态卡滚动归档纪律）"
	@echo "  make check-tutorial-boilerplate  精讲套话软检查（D-v40-4=B；不进 verify-gate）"
	@echo "  make verify-copy  学员文案标准术语检查（Swift 字符串 + Drill 核心字段）"
	@echo "  make install-hooks  安装 git 钩子（pre-push 内容不变量门禁）"
	@echo "  make tutorial-ledger  生成精讲资产台账（docs/research/精讲资产台账.md）"
	@echo "  make archive      Release Archive（生成 .xcarchive）"
	@echo "  make export       从 Archive 导出 IPA"
	@echo "  make upload       上传 IPA 到 App Store Connect"
	@echo "  make screenshot   当前运行的模拟器截图"
	@echo "  make open         用 Xcode 打开项目"
	@echo "  make clean        清理 build/ 目录"
	@echo "  make sim-test     从有上限的设备池独占借用模拟器并测试"
	@echo "  make test-storekit  在隔离包/iOS17受管设备验证真实本地StoreKit交易（避开FB22237318）"
	@echo "  make test-work-status / test-work-clean  查看本地测试保留项 / 重试完成项清理"
	@echo "  make sim-inventory / sim-clean / sim-clean-apply  设备清单 / 回收预览 / 回收已释放临时设备"
	@echo "  make dsym         从 Archive 提取 dSYM"
	@echo "────────────────────────────────────"
	@echo "  变量覆盖示例："
	@echo "  make build SIM_DEVICE='iPhone 17 Pro Max'"
	@echo "  make run PREMIUM=0"
	@echo "  make archive SCHEME=BilliardTrainer"
	@echo ""

# ────────────────────────────────────────────
# Xcode 工程重生成
# Resources/{Drills,Plans,Videos,DrillThumbnails} 在 project.yml 的 sources 下用
# `type: folder` + `buildPhase: resources` 声明，xcodegen 原生生成 folder reference，
# 因此可直接 `xcodegen generate`，无需事后补丁（旧 patch-pbxproj-folder-refs.py 已废弃）。
# ────────────────────────────────────────────
.PHONY: xcodegen
xcodegen:
	@echo "→ xcodegen generate ..."
	@cd $(PROJECT_ROOT) && xcodegen generate
	@echo "✅ Xcode 工程已重生成"

# ────────────────────────────────────────────
# Debug 构建
# ────────────────────────────────────────────
.PHONY: build
build:
	@echo "→ Debug 构建..."
	@mkdir -p $(DERIVED_DATA)
	xcodebuild \
	  $(PROJECT_FLAG) \
	  -scheme $(SCHEME) \
	  -configuration Debug \
	  -derivedDataPath $(DERIVED_DATA) \
	  -destination '$(TEST_DESTINATION)' \
	  build
	@echo "✅ Debug 构建完成"

# Explicit optimized device diagnostic build; does not install or launch tests.
.PHONY: build-device-profile
build-device-profile:
	@mkdir -p $(BUILD_DIR)/DeviceProfile
	xcodebuild $(PROJECT_FLAG) -scheme $(SCHEME) -configuration Debug \
	  -derivedDataPath $(BUILD_DIR)/DeviceProfile -destination 'generic/platform=iOS' \
	  SWIFT_OPTIMIZATION_LEVEL=-O build

# ────────────────────────────────────────────
# Debug 构建 + 安装 + 启动到模拟器（一条龙）
# 现象「build succeeded 但模拟器没反应」＝ make build 只编译不安装/启动；用 make run。
#
# simctl launch 不会注入 Scheme 里的 Products.storekit，模拟器买不成 Pro。
# PREMIUM=1（默认）传 -forcePremium，并持久化到 UserDefaults；点桌面图标仍是 Pro。
# 要看免费档：make run PREMIUM=0（传 -resetDebugPremium，清掉持久解锁）。
# ⛔ 不要删掉这两个启动参数去「只装不注入」——付费墙会空、CTA 会灰。
# ────────────────────────────────────────────
APP_NAME  ?= CuePhys
BUNDLE_ID ?= com.youbilliards.cuephys
APP_PATH  := $(DERIVED_DATA)/Build/Products/Debug-iphonesimulator/$(APP_NAME).app
PREMIUM   ?= 1

.PHONY: run _sim-run
run: build
	@$(SIM_LIFECYCLE) run --task make-run --keep-booted 'Interactive make run' --destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' -- \
	  make -f "$(PROJECT_ROOT)/scripts/Makefile" _sim-run SIM_DEVICE='{udid}'

# Internal recipe; the public run target owns the host-wide simulator lease.
_sim-run:
	@test -n "$$QIUJI_SIMULATOR_LEASE_TOKEN" || (echo "Use make run to acquire a simulator lease"; exit 1)
	@echo "→ 启动模拟器 $(SIM_DEVICE)..."
	@open -a Simulator
	@xcrun simctl boot "$(SIM_DEVICE)" 2>/dev/null || true
	@xcrun simctl bootstatus "$(SIM_DEVICE)" -b >/dev/null 2>&1 || true
	@echo "→ 安装 $(APP_PATH)"
	@xcrun simctl install "$(SIM_DEVICE)" "$(APP_PATH)"
	@if [ "$(PREMIUM)" = "1" ]; then \
	  echo "→ 启动 $(BUNDLE_ID)（-forcePremium）"; \
	  xcrun simctl launch "$(SIM_DEVICE)" "$(BUNDLE_ID)" -forcePremium; \
	else \
	  echo "→ 启动 $(BUNDLE_ID)（免费档，-resetDebugPremium）"; \
	  xcrun simctl launch "$(SIM_DEVICE)" "$(BUNDLE_ID)" -resetDebugPremium; \
	fi
	@echo "✅ 已在模拟器启动 $(APP_NAME)"

# ────────────────────────────────────────────
# 单元测试
# ────────────────────────────────────────────
.PHONY: test-storekit
# iOS 26.3 StoreKitTest fails to save its catalog (Apple FB22237318).
# Keep the existing transaction assertions; use the verified iOS 17 fleet role.
test-storekit:
	@$(LOCAL_TEST_LIFECYCLE) run --task storekit-regression $(if $(strip $(TEST_KEEP_REASON)),--hold '$(TEST_KEEP_REASON)',) -- python3 "$(PROJECT_ROOT)/scripts/run_storekit_tests.py" --work '{work}' --evidence '{evidence}'

.PHONY: test _test
test:
ifeq ($(TEST_ACTION),test)
	@$(LOCAL_TEST_LIFECYCLE) run --task "$(TEST_TASK)" $(if $(strip $(TEST_KEEP_REASON)),--hold "$(TEST_KEEP_REASON)",) -- \
	  make -f "$(PROJECT_ROOT)/scripts/Makefile" _test \
	  BUILD_DIR='{work}' DERIVED_DATA='{work}/DerivedData' TEST_LOG='{evidence}/test-results.log' \
	  TEST_JUNIT='{evidence}/test-results.xml' TEST_RESULT_BUNDLE='{evidence}/tests.xcresult'
else
	@$(MAKE) -f "$(PROJECT_ROOT)/scripts/Makefile" _test
endif

# Internal execution target; build-for-testing/test-without-building are a multi-step
# workflow, so their owner (queue or local lifecycle run) closes the whole workspace.
_test:
	@echo "→ 运行 XCTest..."
	@mkdir -p $(DERIVED_DATA)
	@status=0; pretty_status=0; \
	  $(SIM_TEST_GUARD) xcodebuild \
	    $(if $(strip $(TEST_XCTESTRUN)),-xctestrun '$(TEST_XCTESTRUN)',$(PROJECT_FLAG) -scheme $(SCHEME)) \
	    -configuration $(TEST_CONFIGURATION) \
	    -derivedDataPath $(DERIVED_DATA) \
	    -destination '$(TEST_DESTINATION)' \
	    $(if $(filter test test-without-building,$(TEST_ACTION)),-parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1,) \
	    $(if $(filter test test-without-building build-for-testing,$(TEST_ACTION)),-enableCodeCoverage $(TEST_CODE_COVERAGE),) \
	    $(TEST_BUILD_SETTINGS) \
	    $(if $(findstring -resultBundlePath,$(TEST_BUILD_SETTINGS)),,$(if $(strip $(TEST_RESULT_BUNDLE)),-resultBundlePath '$(TEST_RESULT_BUNDLE)',)) \
	    $(TEST_SELECTOR) \
	    $(TEST_ACTION) >$(TEST_LOG) 2>&1 || status=$$?; \
	  if command -v xcpretty >/dev/null 2>&1; then \
	    xcpretty --report junit --output "$(TEST_JUNIT)" <$(TEST_LOG) || pretty_status=$$?; \
	  else \
	    echo "⚠️ 未安装 xcpretty，直出 xcodebuild 原始日志"; \
	    sed -n '1,$$p' $(TEST_LOG); \
	  fi; \
	  if [ $$status -ne 0 ]; then \
	    printf '❌ XCTest 失败 (xcodebuild exit=%s)，原始日志: %s\n' "$$status" "$(TEST_LOG)"; \
	    tail -n 200 $(TEST_LOG); \
	    exit $$status; \
	  fi; \
	  if [ $$pretty_status -ne 0 ]; then \
	    printf '❌ xcpretty 报告生成失败 (exit=%s)，原始日志: %s\n' "$$pretty_status" "$(TEST_LOG)"; \
	    exit $$pretty_status; \
	  fi
	@echo "✅ 测试完成，原始日志: $(TEST_LOG)；若安装 xcpretty，JUnit: $(TEST_JUNIT)"

# ────────────────────────────────────────────
# 走位序列离线复现（#11，ADR-P11-04 / ADR-P11-10）
# 输入：content/position_play/sequences/*.json（真相源，编排台录制直写、进 git）
#       渲染前自动同步进 build/position_play_sequences/ 收件箱（临时试渲可直接丢进收件箱）
# 输出：build/position_play_export/<名称>.mp4 + .gif（物理引擎逐 Step 复现渲染）
# ────────────────────────────────────────────
SEQUENCE_CONTENT_DIR := $(PROJECT_ROOT)/content/position_play/sequences

.PHONY: position-export
position-export:
	@echo "→ 走位序列复现导出..."
	@mkdir -p $(BUILD_DIR)/position_play_sequences $(DERIVED_DATA)
	@if ls $(SEQUENCE_CONTENT_DIR)/*.json >/dev/null 2>&1; then \
	  cp -f $(SEQUENCE_CONTENT_DIR)/*.json $(BUILD_DIR)/position_play_sequences/; \
	  echo "  已同步内容库序列: $$(ls $(SEQUENCE_CONTENT_DIR)/*.json | wc -l | tr -d ' ') 个"; \
	fi
	@touch $(BAKE_GATE_FLAG)
	$(SIM_LIFECYCLE) run --task position-export --destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' -- xcodebuild \
	  $(PROJECT_FLAG) \
	  -scheme $(SCHEME) \
	  -configuration Debug \
	  -derivedDataPath $(DERIVED_DATA) \
	  -destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' \
	  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
	  -only-testing:CuePhysTests/PositionPlaySequenceExportRunnerTests \
	  $(BAKE_GATE_ENV) \
	  test; \
	  status=$$?; rm -f $(BAKE_GATE_FLAG); test $$status -eq 0
	@echo "✅ 产物目录: $(BUILD_DIR)/position_play_export"

.PHONY: position-export-stills
position-export-stills:
	@echo "→ 走位序列静帧-only 导出（开局图取首杆 before）..."
	@mkdir -p $(BUILD_DIR)/position_play_sequences $(BUILD_DIR)/position_play_export $(DERIVED_DATA)
	@touch $(BUILD_DIR)/position_play_export/.stills-only
	@if ls $(SEQUENCE_CONTENT_DIR)/*.json >/dev/null 2>&1; then \
	  cp -f $(SEQUENCE_CONTENT_DIR)/*.json $(BUILD_DIR)/position_play_sequences/; \
	  echo "  已同步内容库序列: $$(ls $(SEQUENCE_CONTENT_DIR)/*.json | wc -l | tr -d ' ') 个"; \
	fi
	@touch $(BAKE_GATE_FLAG)
	$(SIM_LIFECYCLE) run --task position-export-stills --destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' -- xcodebuild \
	  $(PROJECT_FLAG) \
	  -scheme $(SCHEME) \
	  -configuration Debug \
	  -derivedDataPath $(DERIVED_DATA) \
	  -destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' \
	  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
	  -only-testing:CuePhysTests/PositionPlaySequenceExportRunnerTests \
	  $(BAKE_GATE_ENV) \
	  test; \
	  status=$$?; rm -f $(BAKE_GATE_FLAG); test $$status -eq 0
	@rm -f $(BUILD_DIR)/position_play_export/.stills-only
	@echo "✅ 静帧已更新: $(BUILD_DIR)/position_play_export"

# ────────────────────────────────────────────
# 动作库缩略图烘焙（问题集合 v29 W1）
# 输入：Resources/Drills/**/*.json 的 animation（Bundle 内）
# 输出：CuePhys/Resources/DrillThumbnails/<drill_id>.png（folder ref，进 App Bundle）
# 本体 = `-only-testing` 限定 runner；环境变量/标志文件只是 runner 内部的门。
# 渲染确定性 ⇒ 内容未变时 PNG 字节可能完全相同、git 无 diff，属正常。
# ────────────────────────────────────────────
THUMBNAIL_DIR := $(PROJECT_ROOT)/CuePhys/Resources/DrillThumbnails

.PHONY: thumbnails
thumbnails:
	@echo "→ 动作库缩略图烘焙 → $(THUMBNAIL_DIR)"
	@mkdir -p $(BUILD_DIR) $(DERIVED_DATA) "$(THUMBNAIL_DIR)"
	@touch $(BAKE_GATE_FLAG)
	$(SIM_LIFECYCLE) run --task thumbnails --destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' -- xcodebuild \
	  $(PROJECT_FLAG) \
	  -scheme $(SCHEME) \
	  -configuration Debug \
	  -derivedDataPath $(DERIVED_DATA) \
	  -destination 'platform=iOS Simulator,name=$(SIM_DEVICE),OS=latest' \
	  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
	  -only-testing:CuePhysTests/DrillThumbnailBakeRunnerTests/test_bakeAllThumbnails \
	  $(BAKE_GATE_ENV) \
	  QIUJI_THUMBNAIL_OUTPUT_DIR="$(THUMBNAIL_DIR)" \
	  TEST_RUNNER_QIUJI_THUMBNAIL_OUTPUT_DIR="$(THUMBNAIL_DIR)" \
	  test; \
	  status=$$?; rm -f $(BAKE_GATE_FLAG); test $$status -eq 0
	@echo "✅ 缩略图已烘焙: $$(ls "$(THUMBNAIL_DIR)"/*.png | wc -l | tr -d ' ') 个 → $(THUMBNAIL_DIR)"

# ────────────────────────────────────────────
# 试打球形同步（方案 20260709-动作库试打模式 D4）
# 输入：content/position_play/sequences/drill_c*.json（真相源，批量出片台产出，
#       与视频示范同源）；seq_* 非 drill 序列不参与。
# 输出：CuePhys/Resources/DrillBoards/（蓝色文件夹引用，进 App Bundle）
# 序列在批量出片台更新后重跑本命令即可刷新试打球形（含删除失效文件）。
# ────────────────────────────────────────────
DRILL_BOARDS_DIR := $(PROJECT_ROOT)/CuePhys/Resources/DrillBoards
# Optional scoped publication, e.g. TRYOUT_DRILL_IDS='drill_c031 drill_c085'.
# Excluded drills remain protected from rsync --delete.
TRYOUT_DRILL_IDS ?=
TRYOUT_SYNC_INCLUDES = $(if $(strip $(TRYOUT_DRILL_IDS)),$(foreach drill,$(TRYOUT_DRILL_IDS),--include='$(drill)__*.json' --include='$(drill)-*.json'),--include='drill_c*.json')

.PHONY: tryout-sync
tryout-sync:
	@echo "→ 同步 drill 序列 → $(DRILL_BOARDS_DIR)"
	@mkdir -p "$(DRILL_BOARDS_DIR)"
	@rsync -a --checksum --delete \
	  $(TRYOUT_SYNC_INCLUDES) --exclude='*' \
	  "$(SEQUENCE_CONTENT_DIR)/" "$(DRILL_BOARDS_DIR)/"
	@echo "✅ 已同步 $$(ls "$(DRILL_BOARDS_DIR)" | wc -l | tr -d ' ') 个球形序列"

# ────────────────────────────────────────────
# 精讲配图发布（v25 W4 / D-v25-2 / D-v25-10）
# PNG 母版 Resources/DrillTutorials（4.9 GB，含孤儿帧，不进包不进 git）
#   → 发布 Resources/TutorialFigures（仅被引用者，HEIC q70，约 112 MB，进包进 git）
# folder reference 整目录打包，母版与发布图必须分家，否则孤儿帧必然进包。
# 母版变更或新增精讲引用后须重跑；`make verify-gate` 会校验发布集与新鲜度。
# ────────────────────────────────────────────
.PHONY: tutorial-figures
tutorial-figures:
	@python3 $(PROJECT_ROOT)/scripts/publish_tutorial_figures.py $(ARGS)

# ────────────────────────────────────────────
# 精讲资产同步校验
# 序列 JSON 更新后跑一次，确认出片产物、回填图、精讲引用与结构都跟上了。
# 逐段说明与退出码见 scripts/verify_tutorial_sync.py 文件头。
# ────────────────────────────────────────────
.PHONY: verify-tutorials
verify-tutorials:
	@python3 $(PROJECT_ROOT)/scripts/verify_tutorial_sync.py $(ARGS)

# ────────────────────────────────────────────
# 内容不变量门禁（问题集合 v29 W9；契约 §7）
# verify-gate           = pre-push 钩子的入口。阻塞 C1/C2/C3/C4/I5/I6a/I6b/I7/I8/I9/I10/I11/I12/I13
#                         （v26 W13：C4 已从 GATE_EXEMPT_CHECKS 移除并转正；
#                          v31 W4：I6a/I6b 剂量口径与 I11 官方计划校验接入，均为阻塞项；
#                          v37 W1：I12 六轴 load 齐全/值域/代表分接入，均为阻塞项；
#                          v37 W5：I13 排课规则接入，均为阻塞项）
#                         + 用户数据同步双端对齐 D0/D1（v36 W4，Swift DTO ↔ Mongoose schema，
#                           见 scripts/verify_sync_schema_alignment.py 文件头；D2/D3 为 WARN）。
# invariant-selftest    = 构造性用例：每个检查项都在影子内容库上制造一处不一致，
#                         证明它真会报错（不是永远 PASS 的空壳）。
# install-hooks         = 把 scripts/hooks/* 装进 .git/hooks（git 不跟踪 .git/hooks，
#                         每个克隆都要手动装一次）。
# ────────────────────────────────────────────
.PHONY: verify-gate
verify-gate:
	@python3 $(PROJECT_ROOT)/scripts/k-ball-consumer/verify.py
	@python3 $(PROJECT_ROOT)/scripts/verify_tutorial_sync.py --gate $(ARGS)
	@python3 $(PROJECT_ROOT)/scripts/publish_tutorial_figures.py --check
	@python3 $(PROJECT_ROOT)/scripts/verify_sync_schema_alignment.py --gate
	@python3 $(PROJECT_ROOT)/scripts/verify_billiard_copy_terms.py
	@python3 $(PROJECT_ROOT)/scripts/verify_v47_ui_baseline.py

# 双端对齐检查的构造性用例走它自己的 --selftest（v36 W4）：它的影子副本是
# Swift 源 + backend/src/models + node_modules 符号链接，与 selftest_content_invariants.py
# 的「内容库目录副本 + --baselines/--only」fixture 模型不同构，硬塞进那个 harness
# 要改它的 fixture 与 CLI 形状；这里在同一个入口下并列调用即可。
.PHONY: invariant-selftest
invariant-selftest:
	@python3 $(PROJECT_ROOT)/scripts/selftest_content_invariants.py $(ARGS)
	@python3 $(PROJECT_ROOT)/scripts/verify_sync_schema_alignment.py --selftest
	@python3 $(PROJECT_ROOT)/scripts/verify_billiard_copy_terms.py --selftest

# ────────────────────────────────────────────
# 进度文档体积门禁（2026-08-09 上下文瘦身）
# PROGRESS.md「当前状态」/ hub 状态卡「最近完成」超 12 条或文件超 100 KB 即 FAIL；
# 处置 = 把最旧条目移入对应归档文件，⛔ 禁止上调脚本阈值放行。
# ────────────────────────────────────────────
# v40 W8：套话软检查。D-v40-4=B，⛔ 不接入 verify-gate。
.PHONY: check-tutorial-boilerplate
check-tutorial-boilerplate:
	@python3 $(PROJECT_ROOT)/scripts/check_tutorial_boilerplate.py $(ARGS)

.PHONY: verify-copy
verify-copy:
	@python3 $(PROJECT_ROOT)/scripts/verify_billiard_copy_terms.py

.PHONY: verify-doc-size
verify-doc-size:
	@python3 $(PROJECT_ROOT)/scripts/verify_doc_size.py

.PHONY: install-hooks
install-hooks:
	@HOOK_DIR=$$(cd $(PROJECT_ROOT) && cd "$$(git rev-parse --git-path hooks)" && pwd); \
	 for hook in $(PROJECT_ROOT)/scripts/hooks/*; do \
	   install -m 755 "$$hook" "$$HOOK_DIR/$$(basename $$hook)"; \
	   echo "✅ 已安装 $$(basename $$hook) → $$HOOK_DIR"; \
	 done

.PHONY: tutorial-ledger
tutorial-ledger:
	@python3 $(PROJECT_ROOT)/scripts/generate_tutorial_ledger.py

# ────────────────────────────────────────────
# Release Archive
# ────────────────────────────────────────────
.PHONY: archive
archive:
	@echo "→ Release Archive..."
	@mkdir -p $(BUILD_DIR)
	xcodebuild \
	  $(PROJECT_FLAG) \
	  -scheme $(SCHEME) \
	  -configuration Release \
	  -derivedDataPath $(DERIVED_DATA) \
	  -archivePath $(ARCHIVE_PATH) \
	  -destination 'generic/platform=iOS' \
	  archive
	@python3 "$(PROJECT_ROOT)/scripts/verify_release_identity.py" --app "$(ARCHIVE_PATH)/Products/Applications/CuePhys.app"
	@echo "✅ Archive 完成: $(ARCHIVE_PATH)"
	@$(MAKE) dsym

# ────────────────────────────────────────────
# Export IPA（需要 ExportOptions.plist）
# ────────────────────────────────────────────
.PHONY: export
export: archive
	@echo "→ 导出 IPA..."
	@if [ ! -f $(PROJECT_ROOT)/scripts/ExportOptions.plist ]; then \
	  echo "⚠️  scripts/ExportOptions.plist 不存在，请先创建（见注释）"; \
	  exit 1; \
	fi
	xcodebuild \
	  -exportArchive \
	  -archivePath $(ARCHIVE_PATH) \
	  -exportOptionsPlist $(PROJECT_ROOT)/scripts/ExportOptions.plist \
	  -exportPath $(EXPORT_PATH)
	@python3 "$(PROJECT_ROOT)/scripts/verify_release_identity.py" --ipa "$(EXPORT_PATH)/CuePhys.ipa" --require-distribution
	@echo "✅ IPA 导出完成: $(EXPORT_PATH)"

# ExportOptions.plist 示例（手动创建 scripts/ExportOptions.plist）：
# <?xml version="1.0" encoding="UTF-8"?>
# <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "...">
# <plist version="1.0"><dict>
#   <key>method</key><string>app-store-connect</string>
#   <key>teamID</key><string>YOUR_TEAM_ID</string>
#   <key>uploadSymbols</key><true/>
#   <key>uploadBitcode</key><false/>
# </dict></plist>

# ────────────────────────────────────────────
# 上传到 App Store Connect
# ────────────────────────────────────────────
.PHONY: upload
upload: export
	@echo "→ 上传到 App Store Connect..."
	@echo "⚠️  [HUMAN] 此步骤需要 App Store Connect API Key（.p8 文件）"
	@echo "   方式一（推荐）：在 Xcode Organizer 手动上传"
	@echo "   方式二（xcrun altool，需配置 API Key）："
	@echo "   xcrun altool --upload-app -f $(EXPORT_PATH)/$(SCHEME).ipa \\"
	@echo "     --apiKey <KEY_ID> --apiIssuer <ISSUER_ID> --type ios"

# ────────────────────────────────────────────
# 模拟器截图
# ────────────────────────────────────────────
.PHONY: screenshot
screenshot:
	@echo "→ 截取当前运行模拟器屏幕..."
	@mkdir -p $(SCREENSHOTS)
	@SCREEN_NUM=$${SCREEN:-$(shell ls $(SCREENSHOTS)/screenshot_*.png 2>/dev/null | wc -l | tr -d ' ')}; \
	 SCREEN_NUM=$$((SCREEN_NUM + 1)); \
	 OUT=$(SCREENSHOTS)/screenshot_$$SCREEN_NUM.png; \
	 xcrun simctl io booted screenshot $$OUT; \
	 echo "✅ 截图保存至: $$OUT"

# ────────────────────────────────────────────
# 提取 dSYM
# ────────────────────────────────────────────
.PHONY: dsym
dsym:
	@DSYM_SRC=$(ARCHIVE_PATH)/dSYMs; \
	 DSYM_DEST=$(BUILD_DIR)/dSYMs; \
	 if [ -d "$$DSYM_SRC" ]; then \
	   mkdir -p $$DSYM_DEST; \
	   cp -R $$DSYM_SRC/* $$DSYM_DEST/; \
	   echo "✅ dSYM 提取至: $$DSYM_DEST"; \
	 else \
	   echo "ℹ️  无 dSYM（模拟器构建或未开启符号）"; \
	 fi

# ────────────────────────────────────────────
# 打开项目
# ────────────────────────────────────────────
.PHONY: open
open:
	@if [ -d $(WORKSPACE) ]; then \
	  open $(WORKSPACE); \
	else \
	  open $(XCODEPROJ); \
	fi

# ────────────────────────────────────────────
# 清理
# ────────────────────────────────────────────
.PHONY: clean
clean:
	@echo "→ 清理 build/ ..."
	rm -rf $(BUILD_DIR)
	@echo "✅ 清理完成"

# Independent S1 camera trial; different bundle ID and generated plist/project.
CAMERA_EXPERIMENT_DIR := $(BUILD_DIR)/camera-surface-experiment
.PHONY: camera-surface-project camera-surface-device
camera-surface-project:
	ruby $(PROJECT_ROOT)/scripts/prepare-camera-surface-experiment.rb

camera-surface-device: camera-surface-project
	xcodebuild -project $(CAMERA_EXPERIMENT_DIR)/CameraSurfaceLab.xcodeproj \
	  -scheme CuePhys -configuration Debug -destination 'generic/platform=iOS' \
	  -derivedDataPath $(CAMERA_EXPERIMENT_DIR)/DerivedData -allowProvisioningUpdates \
	  SWIFT_OPTIMIZATION_LEVEL=-O build

# Host-wide lifecycle: all worktrees share leases outside build/.
SIM_TASK ?= automated-test
SIM_TYPE ?= com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro
SIM_RUNTIME ?= com.apple.CoreSimulator.SimRuntime.iOS-26-3
.PHONY: sim-inventory sim-clean sim-clean-apply sim-test sim-lifecycle-check
sim-inventory:
	@$(SIM_LIFECYCLE) inventory
sim-clean:
	@$(SIM_LIFECYCLE) cleanup
sim-clean-apply:
	@$(SIM_LIFECYCLE) cleanup --apply
sim-test:
	@python3 "$(PROJECT_ROOT)/scripts/simulator_fleet.py" run --task "$(SIM_TASK)" --type "$(SIM_TYPE)" --runtime "$(SIM_RUNTIME)" -- \
	  make -f "$(PROJECT_ROOT)/scripts/Makefile" test TEST_TASK="$(SIM_TASK)" TEST_DESTINATION='platform=iOS Simulator,id={udid}'
sim-lifecycle-check:
	@python3 -m unittest discover -s "$(PROJECT_ROOT)/scripts/simulator-lifecycle" -v

.PHONY: test-work-status test-work-clean test-work-complete test-work-check
test-work-status:
	@$(LOCAL_TEST_LIFECYCLE) status
test-work-clean:
	@$(LOCAL_TEST_LIFECYCLE) cleanup
.PHONY: storage-status test-evidence-preview test-evidence-clean
storage-status:
	@$(LOCAL_TEST_LIFECYCLE) storage-status
test-evidence-preview:
	@$(LOCAL_TEST_LIFECYCLE) evidence-cleanup
test-evidence-clean:
	@$(LOCAL_TEST_LIFECYCLE) evidence-cleanup --apply
test-work-complete:
	@$(LOCAL_TEST_LIFECYCLE) complete --id "$(TEST_RUN_ID)" --reason "$(TEST_COMPLETE_REASON)"
test-work-check:
	@python3 -m unittest discover -s "$(PROJECT_ROOT)/scripts/local-test-lifecycle" -v
