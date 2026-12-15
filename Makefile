SWIFT_APP := bin/ui/swift_app

run.ui:
	$(SWIFT_APP)/package_app.sh
	open $(SWIFT_APP)/AdvancedBibleQueryApp.app

do.test.all:
	cd $(SWIFT_APP) && swift test

# 會打真的外部聖經網站（BibleGateway、信望愛、holybible.or.kr）
do.test.network:
	cd $(SWIFT_APP) && REMA_NETWORK_TESTS=1 swift test

# UI smoke test：真的跑 App（會開視窗），依序打開每個頁面截圖、比對畫面文字，確認舊頁面沒壞
# 結果在 $(SWIFT_APP)/.build/ui-smoke/（report.json + 各頁 PNG）
do.test.ui:
	$(SWIFT_APP)/ui_smoke.sh
